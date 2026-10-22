;; src/vimado/ai/history.fnl
(local json (require :vimado.vendor.dkjson))
(import-macros {: push! : with-file} :vimado.ai.macros)
(local M {})

(fn M.load [path]
  (with-file [f _ path :r] {}
    (let [raw (: f :read :*a)]
      (if (or (not raw) (= raw ""))
          {}
          (let [(data _ err) (json.decode raw)]
            (if (or err (not= (type data) :table))
                {}
                data))))))

(fn M.save [path msgs]
  (let [tmp (.. path :.tmp)
        (f err) (io.open tmp :w)]
    (if (not f)
        (values nil (.. "history: cannot write to " tmp ": " (tostring err)))
        (do
          (: f :write (json.encode msgs))
          (: f :close)
          (let [ok (os.rename tmp path)]
            (if ok
                true
                (do
                  (os.remove tmp)
                  (values nil (.. "history: rename failed for " path)))))))))

(fn M.append [path msg]
  (let [msgs (M.load path)]
    (push! msgs msg)
    (M.save path msgs)))

(fn M.trim [msgs limit]
  (if (<= (# msgs) limit)
      msgs
      (let [start (+ (- (# msgs) limit) 1)]
        (fcollect [i start (# msgs)]
          (. msgs i)))))

(fn M.archive [path]
  (let [dir (or (: path :match "^(.*)/[^/]+$") ".")
        ts (os.time)
        dest (.. dir "/history-" ts ".json")
        ok (os.rename path dest)]
    (when (not ok)
      (let [src (io.open path :r)]
        (when src
          (let [content (: src :read :*a)]
            (: src :close)
            (let [dst (io.open dest :w)]
              (when dst
                (: dst :write content)
                (: dst :close)))
            (os.remove path)))))
    (M.save path {})))

(fn M.default_path []
  (let [gears (require :gears)]
    (.. (gears.filesystem.get_xdg_data_home) "/vimado/ai-history.json")))

(fn M.ensure_dir [path]
  (let [dir (: path :match "^(.*)/[^/]+$")]
    (when dir
      (let [gears (require :gears)]
        (gears.filesystem.make_directories dir)))))

M
