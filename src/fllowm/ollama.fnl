;; src/fllowm/ollama.fnl
(local json (require :dkjson))
(local M {})

(fn M.build_request [cfg messages]
  (let [url (string.format "http://%s:%d/api/chat"
                           cfg.ollama.host cfg.ollama.port)
        body (json.encode {:model cfg.ollama.model
                           :stream false
                           :messages messages})]
    ["curl"
     "--silent"
     "--max-time" (tostring cfg.ollama.timeout)
     "-H" "Content-Type: application/json"
     "-d" body
     url]))

(fn M.parse_response [raw host port model]
  (if (or (not raw) (= raw ""))
      (values nil (.. "ollama [host:" host ":" port " model:" model "] empty response"))
      (let [(wrapper _ err) (json.decode raw)]
        (if (or err (not= (type wrapper) :table))
            (values nil (.. "ollama [host:" host ":" port " model:" model "] malformed JSON response: " (tostring err)))
            (if (or (not wrapper.message)
                    (not= (type wrapper.message.content) :string))
                (values nil (.. "ollama [host:" host ":" port " model:" model "] API error: "
                                (tostring (or wrapper.error "missing message.content"))))
                (let [raw-content wrapper.message.content
                      stripped (or (: raw-content :match
                                      "^%s*```[^\n]*\n(.-)```%s*$")
                                   raw-content)
                      content (: stripped :match "^%s*(.-)%s*$")
                      (envelope _ inner-err) (json.decode content)]
                  (if (or inner-err (not= (type envelope) :table))
                      (values nil (.. "ollama [host:" host ":" port " model:" model "] LLM response content is not valid JSON: "
                                      (: content :sub 1 200)))
(if (not envelope.type)
                           (values nil (.. "ollama [host:" host ":" port " model:" model "] envelope missing 'type' field"))
                           (values envelope nil)))))))))

(fn M.send [cfg messages on_response on_error]
  (let [awful (require :awful)
        cmd (M.build_request cfg messages)
        host cfg.ollama.host
        port cfg.ollama.port
        model cfg.ollama.model]
    (awful.spawn.easy_async cmd
      (fn [stdout stderr _ code]
        (if (not= code 0)
            (on_error (string.format "ollama [host:" host ":" port " model:" model "] curl failed (exit %d): %s"
                                     code (or stderr "")))
            (let [(envelope err) (M.parse_response stdout host port model)]
              (if err
                  (on_error err)
                  (on_response envelope))))))))

M
