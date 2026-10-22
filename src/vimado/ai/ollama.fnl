;; src/vimado/ai/ollama.fnl
(local json (require :vimado.vendor.dkjson))
(local M {})

(fn M.build_request [cfg messages]
  (let [api (or cfg.ollama.api "ollama")
        endpoint (if (= api "openai") "/v1/chat/completions" "/api/chat")
        url (string.format "http://%s:%d%s" cfg.ollama.host cfg.ollama.port endpoint)
        max-tokens (or cfg.ollama.max_tokens 1024)
        body (json.encode {:model cfg.ollama.model
                           :stream false
                           :max_tokens max-tokens
                           :messages messages})]
    ["curl"
     "--silent"
     "--max-time" (tostring cfg.ollama.timeout)
     "-H" "Content-Type: application/json"
     "-d" body
     url]))

(fn M.parse_response [raw host port model api]
  (let [api (or api "ollama")]
    (if (or (not raw) (= raw ""))
        (values nil (.. "ollama [host:" (tostring host) ":" (tostring port) " model:" (tostring model) "] empty response"))
        (let [(wrapper _ err) (json.decode raw)]
          (if (or err (not= (type wrapper) :table))
              (values nil (.. "ollama [host:" (tostring host) ":" (tostring port) " model:" (tostring model) "] malformed JSON response: " (tostring err)))
              (let [c1 (and wrapper.choices (. wrapper.choices 1))
                    content (if (= api "openai")
                                (and c1 c1.message c1.message.content)
                                (and wrapper.message wrapper.message.content))
                    api-err (if (= api "openai")
                                (and wrapper.error
                                     (or wrapper.error.message (tostring wrapper.error)))
                                wrapper.error)]
                (if (not= (type content) :string)
                    (values nil (.. "ollama [host:" (tostring host) ":" (tostring port) " model:" (tostring model) "] API error: "
                                    (tostring (or api-err "missing content"))))
                    (let [no-open  (: content :gsub "^%s*```[^\n]*\n?" "")
                          stripped (: no-open :gsub "```%s*$" "")
                          trimmed  (: stripped :match "^%s*(.-)%s*$")
                          (envelope _ inner-err) (json.decode trimmed)]
                      (if (or inner-err (not= (type envelope) :table))
                          (values nil (.. "ollama [host:" (tostring host) ":" (tostring port) " model:" (tostring model) "] LLM response content is not valid JSON"
                                          ;; "length" here usually means reasoning ate max_tokens
                                          (if (and c1 c1.finish_reason)
                                              (.. " (finish_reason=" (tostring c1.finish_reason) ")")
                                              "")
                                          ": " (: trimmed :sub 1 200)))
                          (do
                           ;; models sometimes drop `type` when the shape is unambiguous
                           (when (not envelope.type)
                             (if (= (type envelope.name) :string) (set envelope.type :action)
                                 (= (type envelope.code) :string) (set envelope.type :lua)
                                 ;; answer and question dispatch identically
                                 (= (type envelope.text) :string) (set envelope.type :answer)))
                           (if (not envelope.type)
                              (values nil (.. "ollama [host:" (tostring host) ":" (tostring port) " model:" (tostring model) "] envelope missing 'type' field: "
                                              (: trimmed :sub 1 200)))
                              (values envelope nil))))))))))))

(fn M.send [cfg messages on_response on_error]
  (let [awful (require :awful)
        cmd (M.build_request cfg messages)
        host cfg.ollama.host
        port cfg.ollama.port
        model cfg.ollama.model
        api (or cfg.ollama.api "ollama")]
    (awful.spawn.easy_async cmd
      (fn [stdout stderr _ code]
        (if (not= code 0)
            (on_error (string.format "ollama [host:%s:%d model:%s] curl failed (exit %d): %s"
                                     host port model code (or stderr "")))
            (let [(envelope err) (M.parse_response stdout host port model api)]
              (if err
                  (on_error err)
                  (on_response envelope))))))))

(fn M.ping [cfg on-success on-fail]
  (local awful (require :awful))
  (let [host cfg.ollama.host
        port cfg.ollama.port
        api (or cfg.ollama.api "ollama")
        endpoint (if (= api "openai") "/v1/models" "/api/tags")
        url (string.format "http://%s:%d%s" host port endpoint)]
    (awful.spawn.easy_async
      ["curl" "--silent" "--max-time" (tostring cfg.ollama.timeout) url]
      (fn [stdout stderr _ code]
        (if (not= code 0)
            (on-fail (.. "Ollama unreachable at " host ":" (tostring port)))
            (on-success (.. "Ollama connected at " host ":" (tostring port) " — " (or stdout "no models"))))))))

(fn M.list_models [cfg on-success on-fail]
  (local awful (require :awful))
  (let [host cfg.ollama.host
        port cfg.ollama.port
        api (or cfg.ollama.api "ollama")
        endpoint (if (= api "openai") "/v1/models" "/api/tags")
        url (string.format "http://%s:%d%s" host port endpoint)]
    (awful.spawn.easy_async
      ["curl" "--silent" "--max-time" (tostring cfg.ollama.timeout) url]
      (fn [stdout stderr _ code]
        (if (not= code 0)
            (on-fail (.. "Ollama unreachable at " host ":" (tostring port)))
            (let [(models _ err) (json.decode stdout)]
              (if err
                  (on-fail (.. "Ollama [host:" host ":" port "] malformed response: " (tostring err)))
                  (let [names (if (= api "openai")
                                  (and models.data
                                       (table.concat
                                         (icollect [_ m (ipairs models.data)]
                                           (string.format "  - %s" m.id))
                                         "\n"))
                                  (and models.models
                                       (table.concat
                                         (icollect [_ m (ipairs models.models)]
                                           (string.format "  - %s" m.name))
                                         "\n")))]
                    (on-success (or names "No models available"))))))))))

M
