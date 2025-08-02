local M = {}

M._connected_clients = {}

function M.get_token_for_server(_, params, ctx)
   local url = params[1]
   local client_id = ctx.client_id

   local client = vim.lsp.get_client_by_id(client_id)

   local token = client.config.connected.get_credentials(client_id, url)
   if token == vim.NIL or not token or #token == 0 then
      vim.notify(
         "connectedMode is enabled, but config.connected.get_credentials returned nil: starting in local mode.",
         vim.log.levels.WARN
      )
   else
      M._connected_clients[client_id] = true
   end
   return token
end

function M.is_client_connected(client)
   return M._connected_clients[client.client_id] == true
end

function M.resolve_issue(_, ctx)
   local issue_key, file_uri, is_taint_issue, is_dependency_risk
   for _, diagnostic in ipairs(ctx.params.context.diagnostics) do
      if diagnostic.data.serverIssueKey then
         issue_key = diagnostic.data.serverIssueKey
         file_uri = ctx.params.textDocument.uri
         -- TODO: when do we have this
         is_taint_issue = false
         is_depndency_risk = false
      end
   end

   if not issue_key then
      return
   end

   local client = vim.lsp.get_client_by_id(ctx.client_id)
   client:request(
      "sonarlint/checkIssueStatusChangePermitted",
      { folderUri = client.workspace_folders[1].uri, issueKey = issue_key },
      function(err, result)
         if err then
            vim.notify("Cannot check issue change permission: " .. err, vim.log.levels.ERROR)
            return
         end

         if result.permitted == false then
            vim.notify("Status change is not permitted", vim.log.levels.WARN)
            return
         end

         vim.ui.select(result.allowedStatuses, { prompt = "Resolve Issue" }, function(newStatus)
            if not newStatus then
               return
            end

            vim.ui.input({ prompt = "Enter a comment" }, function(comment)
               if not comment then
                  return
               end

               client:notify("sonarlint/changeIssueStatus", {
                  configurationScopeId = client.workspace_folders[1].uri,
                  issueId = issue_key,
                  newStatus = newStatus,
                  fileUri = file_uri,
                  comment = comment,
                  isTaintIssue = is_taint_issue,
               })
            end)
         end)
      end
   )

   -- {
   --   arguments = { "file:///home/marc/Projekte/Open-Source/sonarlint-language-server", "bc135dac-d5c8-4796-8dce-7bad9b4c0f64", "file:///home/marc/Projekte/Open-Source/sonarlint-language-server/src/main/java/org/sonarsource/sonarlint/ls/S
   -- erverMain.java", false },
   --   command = "SonarLint.ResolveIssue",
   --   title = "Resolve this issue"
   -- }
   -- {
   --   bufnr = 1,
   --   client_id = 1,
   --   method = "textDocument/codeAction",
   --   params = {
   --     context = {
   --       diagnostics = { {
   --           code = "java:S106",
   --           data = {
   --             entryKey = "2fa259f1-40fd-4763-aebc-ed02658fadb5",
   --             serverIssueKey = "bc135dac-d5c8-4796-8dce-7bad9b4c0f64"
   --           },
   --           message = "Replace this use of System.err by a logger.",
   --           range = {
   --             ["end"] = {
   --               character = 16,
   --               line = 94
   --             },
   --             start = {
   --               character = 6,
   --               line = 94
   --             }
   --           },
   --           severity = 2,
   --           source = "sonarqube"
   --         } },
   --       triggerKind = 1
   --     },
   --     range = {
   --       ["end"] = {
   --         character = 6,
   --         line = 94
   --       },
   --       start = {
   --         character = 6,
   --         line = 94
   --       }
   --     },
   --     textDocument = {
   --       uri = "file:///home/marc/Projekte/Open-Source/sonarlint-language-server/src/main/java/org/sonarsource/sonarlint/ls/ServerMain.java"
   --     }
   --   },
   --   version = 0
   -- }
end

return M
