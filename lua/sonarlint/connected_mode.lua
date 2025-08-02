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
         -- TODO: couldn't reproduce a tainted or injection issue with local SonarQube community Edition yet.
         --
         -- see: https://docs.sonarsource.com/sonarqube-for-ide/intellij/using/taint-vulnerabilities/
         is_taint_issue = false
         -- TODO: dependency risk analysis is provided by the Enterprise Edition of SonarQube. Thus, I wasn't able yet to debug
         -- and test which values are provided by the command to deduce if the code has to send different requests.
         --
         -- see: https://docs.sonarsource.com/sonarqube-server/latest/advanced-security/best-practices-for-managing-dependency-risks/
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
end

return M
