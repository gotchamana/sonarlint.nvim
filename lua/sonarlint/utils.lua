local M = {}

---@diagnostic disable-next-line: deprecated
M.get_clients = vim.lsp.get_clients or vim.lsp.get_active_clients

function M.is_open_in_editor(uri)
   for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
      if uri == vim.uri_from_bufnr(bufnr) then
         return true
      end
   end
   return false
end

function M.get_sonarlint_client(jdtls_client)
   local clients = M.get_clients({ name = "sonarlint.nvim" })

   if jdtls_client then
      for _, client in ipairs(clients) do
         if client.config.root_dir == jdtls_client.config.root_dir then
            return client
         end
      end
      return nil
   else
      return clients[1]
   end
end

function M.get_jdtls_client(sonarlint_client)
   for _, client in ipairs(M.get_clients()) do
      local command_provider = client.server_capabilities.executeCommandProvider
      local commands = type(command_provider) == "table" and command_provider.commands or {}
      for _, command in ipairs(commands) do
         if command:sub(1, 5) == "java." then
            if client.config.root_dir == sonarlint_client.config.root_dir then
               return client
            end
         end
      end
   end

   return nil
end

function M.html_to_markdown_lines(html, code_block_type)
   local buf = vim.api.nvim_create_buf(false, true)
   local html_lines = {}
   for line in html:gmatch("[^\n]+") do
      table.insert(html_lines, line)
   end
   vim.api.nvim_buf_set_lines(buf, 1, -1, false, html_lines)
   vim.api.nvim_set_option_value("filetype", "html", { buf = buf })

   local parser = vim.treesitter.get_parser(buf, nil, { error = false })
   if not parser then
      vim.notify_once(
         "Cannot convert HTML to Markdown. Make sure you have treesitter and HTML parser installed",
         vim.log.levels.ERROR
      )
      return vim.lsp.util.convert_input_to_markdown_lines(html)
   end

   -- Function to convert children of a node to Markdown
   local function convert_children(node)
      ---@param previous_range nil|Range6
      ---@param current_range Range6
      local function ranges_are_adjacent(previous_range, current_range)
         if not previous_range then
            return false
         end

         -- end at the same line
         return previous_range[4] == current_range[1]
            -- end column is right before start column
            and previous_range[5] == current_range[2]
      end

      ---@param node_inner TSNode
      local function convert_inline_nodes(node_inner)
         local text = ""
         local previous_sibling_range = nil
         for child in node_inner:iter_children() do
            local range = vim.treesitter.get_range(child, buf)
            if child:type() == "text" then
               if not ranges_are_adjacent(previous_sibling_range, range) then
                  text = text .. " "
               end
               text = text .. vim.treesitter.get_node_text(child, buf)
            else
               local a_tag_query = vim.treesitter.query.parse(
                  "html",
                  [[
                     (element
                        (start_tag (tag_name) @_t (#eq? @_t "a")
                           (attribute
                              (attribute_name) @_h (#eq? @_h "href")
                              (quoted_attribute_value (attribute_value) @link)
                           )
                        )
                        (text) @txt
                     )
                  ]]
               )

               local a_it = a_tag_query:iter_captures(child, buf, 0, -1, { all = true })
               local _, start_a_tag = a_it()
               if start_a_tag then
                  local _, _ = a_it()
                  local _, link_attribute = a_it()
                  local _, link_text = a_it()

                  if not ranges_are_adjacent(previous_sibling_range, range) then
                     text = text .. " "
                  end

                  text = text
                     .. "["
                     .. vim.treesitter.get_node_text(link_text, buf)
                     .. "]("
                     .. vim.treesitter.get_node_text(link_attribute, buf)
                     .. ")"
               else
                  local inline_tag_query = vim.treesitter.query.parse(
                     "html",
                     [[
                        (element
                           ; TODO: bold, italic, …
                           (start_tag (tag_name) @_t (#any-of? @_t "code" "b" "strong" "i" "em" "s" "del"))
                           (text) @txt
                        )
                     ]]
                  )

                  local it = inline_tag_query:iter_captures(child, buf, 0, -1, { all = true })

                  local _, start_tag = it()
                  local _, text_element = it()

                  if start_tag then
                     local tag_name = vim.treesitter.get_node_text(start_tag, buf)

                     if not ranges_are_adjacent(previous_sibling_range, range) then
                        text = text .. " "
                     end

                     if tag_name == "code" then
                        text = text .. "`" .. vim.treesitter.get_node_text(text_element, buf) .. "`"
                     elseif tag_name == "b" or tag_name == "strong" then
                        text = text .. "**" .. vim.treesitter.get_node_text(text_element, buf) .. "**"
                     elseif tag_name == "i" or tag_name == "em" then
                        text = text .. "*" .. vim.treesitter.get_node_text(text_element, buf) .. "*"
                     elseif tag_name == "s" or tag_name == "del" then
                        text = text .. "~~" .. vim.treesitter.get_node_text(text_element, buf) .. "~~"
                     end
                  end
               end
            end

            previous_sibling_range = range
         end

         local lines = {}
         for line in text:gmatch("[^\n]+") do
            table.insert(lines, line)
         end
         return lines
      end

      -- Function to convert a node to Markdown
      ---@param node_inner TSNode
      local function convert_node(node_inner)
         local p_query = vim.treesitter.query.parse(
            "html",
            [[
               (element
                 (start_tag (tag_name) @_t (#eq? @_t "p"))
               ) @e
            ]]
         )

         local p_query_it = p_query:iter_captures(node_inner, buf, 0, -1, { all = true })

         for i, matches in p_query_it do
            if i == 2 then
               return convert_inline_nodes(matches)
            end
         end

         local ul_query = vim.treesitter.query.parse(
            "html",
            [[
               ((element
                 (start_tag (tag_name) @_t (#eq? @_t "ul"))
               ) @_ul)
            ]]
         )

         local ul_query_it = ul_query:iter_captures(node_inner, buf, 0, -1, { all = true })

         for i, matches in ul_query_it do
            if i == 2 then
               local li_query = vim.treesitter.query.parse(
                  "html",
                  [[
                     (element
                       (start_tag (tag_name) @_t (#eq? @_t "li"))
                     ) @e
                  ]]
               )

               local li_query_it = li_query:iter_captures(matches, buf, 0, -1, { all = true })

               local lines = {}
               for j, li_matches in li_query_it do
                  if j == 2 then
                     local prefix = " - "
                     local inner_lines = convert_inline_nodes(li_matches)
                     for _, line in ipairs(inner_lines) do
                        table.insert(lines, prefix .. vim.fn.trim(line))
                        prefix = "   "
                     end
                  end
               end

               return lines
            end
         end

         local code_query = vim.treesitter.query.parse(
            "html",
            [[
               (element
                 (start_tag (tag_name) @_t (#eq? @_t "pre"))
                 (text) @txt
               )
            ]]
         )

         local code_query_it = code_query:iter_captures(node_inner, buf, 0, -1, { all = true })

         for i, matches in code_query_it do
            if i == 2 then
               local text = vim.treesitter.get_node_text(matches, buf)
               local lines = { "```" .. code_block_type }
               for line in text:gmatch("[^\n]+") do
                  table.insert(lines, line)
               end
               table.insert(lines, "```")
               return lines
            end
         end

         local heading_query = vim.treesitter.query.parse(
            "html",
            [[
               (element
                 (start_tag (tag_name) @_t (#any-of? @_t "h1" "h2" "h3" "h4" "h5" "h6" ))
                 (text) @e
               )
            ]]
         )
         local heading_query_it = heading_query:iter_captures(node_inner, buf, 0, -1, { all = true })

         local _, heading_tag_name = heading_query_it()
         local _, heading_text = heading_query_it()

         if heading_tag_name then
            local pounds = tonumber(string.sub(vim.treesitter.get_node_text(heading_tag_name, buf), 2))
            local text = vim.treesitter.get_node_text(heading_text, buf)

            ---@diagnostic disable-next-line: param-type-mismatch
            return { string.rep("#", pounds) .. " " .. text }
         end

         -- Fallback to the HTML content
         local text = vim.treesitter.get_node_text(node_inner, buf)
         local lines = {}
         for line in text:gmatch("[^\n]+") do
            table.insert(lines, line)
         end
         return lines
      end

      local markdown_lines = {}
      for child in node:iter_children() do
         for i, line in ipairs(convert_node(child)) do
            if #markdown_lines > 0 and i == 1 then
               table.insert(markdown_lines, "")
            end
            table.insert(markdown_lines, line)
         end
      end
      return markdown_lines
   end

   local tree = parser:parse()[1]:root()
   local markdown = convert_children(tree)

   vim.api.nvim_buf_delete(buf, { force = true })

   return markdown
end

return M
