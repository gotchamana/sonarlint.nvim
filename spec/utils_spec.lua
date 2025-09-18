local utils = require("sonarlint.utils")

describe("sonarlint.utils", function()
   describe("html_to_markdown_lines", function()
      it("converts simple HTML to Markdown", function()
         local html = "Hello, world!"
         local expected = { "Hello, world!" }
         local result = utils.html_to_markdown_lines(html, "lua")
         assert.are.same(expected, result)
      end)

      it("converts paragraph with bold and italics", function()
         local html = [[
            <p>This is a <b>bold</b> text example.</p>
            <p>This is a <strong>bold</strong> text example.</p>
            <p>This is an <i>italic</i> text example.</p>
            <p>This is an <em>italic</em> text example.</p>
            <p>This is a <s>strikethrough</s> text example.</p>
            <p>This is a <del>strikethrough</del> text example.</p>
         ]]
         local expected = {
            "This is a **bold** text example.",
            "",
            "This is a **bold** text example.",
            "",
            "This is an *italic* text example.",
            "",
            "This is an *italic* text example.",
            "",
            "This is a ~~strikethrough~~ text example.",
            "",
            "This is a ~~strikethrough~~ text example.",
         }
         local result = utils.html_to_markdown_lines(html, "lua")
         assert.are.same(expected, result)
      end)

      it("converts HTML list to Markdown list", function()
         local html = "<ul><li>Item 1</li><li>Item 2</li></ul>"
         local expected = { " - Item 1", " - Item 2" }
         local result = utils.html_to_markdown_lines(html, "lua")
         assert.are.same(expected, result)
      end)

      it("converts HTML code block to Markdown code block", function()
         local html = '<pre>print("Hello")</pre>'
         local expected = { "```lua", 'print("Hello")', "```" }
         local result = utils.html_to_markdown_lines(html, "lua")
         assert.are.same(expected, result)
      end)

      it("converts with convert_input_to_markdown_lines from LSP util if treesitter parser is not available", function()
         -- Mock the treesitter.get_parser to return nil
         local get_parser_orig = vim.treesitter.get_parser
         vim.treesitter.get_parser = function()
            return nil
         end

         local html = "<p>Hello, world!</p>"
         local expected = { "<p>Hello, world!</p>" }
         local result = utils.html_to_markdown_lines(html, "lua")
         assert.are.same(expected, result)

         -- Restore original function
         vim.treesitter.get_parser = get_parser_orig
      end)

      it("converts java:S899 rule", function()
         local html = [[
            <p>When the return value of a function call contains the operation status code, this value should be tested to make sure the operation completed successfully.</p>
            <p>This rule raises an issue when the return values of the following are ignored:</p>
            <ul>
              <li> <code>java.io.File</code> operations that return a status code (except <code>mkdirs</code>) </li>
              <li> <code>Iterator.hasNext()</code> </li>
              <li> <code>Enumeration.hasMoreElements()</code> </li>
              <li> <code>Lock.tryLock()</code> </li>
              <li> non-void <code>Condition.await*</code> methods </li>
              <li> <code>CountDownLatch.await(long, TimeUnit)</code> </li>
              <li> <code>Semaphore.tryAcquire</code> </li>
              <li> <code>BlockingQueue</code>: <code>offer</code>, <code>remove</code> </li>
            </ul>
            <h3>Noncompliant code example</h3>
            <pre>
            public void doSomething(File file, Lock lock) {
              file.delete();  // Noncompliant
              // ...
              lock.tryLock(); // Noncompliant
            }
            </pre>
            <h3>Compliant solution</h3>
            <pre>
            public void doSomething(File file, Lock lock) {
              if (!lock.tryLock()) {
                // lock failed; take appropriate action
              }
              if (!file.delete()) {
                // file delete failed; take appropriate action
              }
            }
            </pre>
         ]]
         local expected = {
            "When the return value of a function call contains the operation status code, this value should be tested to make sure the operation completed successfully.",
            "",
            "This rule raises an issue when the return values of the following are ignored:",
            "",
            " - `java.io.File` operations that return a status code (except `mkdirs`)",
            " - `Iterator.hasNext()`",
            " - `Enumeration.hasMoreElements()`",
            " - `Lock.tryLock()`",
            " - non-void `Condition.await*` methods",
            " - `CountDownLatch.await(long, TimeUnit)`",
            " - `Semaphore.tryAcquire`",
            " - `BlockingQueue`: `offer`, `remove`",
            "",
            "### Noncompliant code example",
            "",
            "```java",
            "public void doSomething(File file, Lock lock) {",
            "              file.delete();  // Noncompliant",
            "              // ...",
            "              lock.tryLock(); // Noncompliant",
            "            }",
            "```",
            "",
            "### Compliant solution",
            "",
            "```java",
            "public void doSomething(File file, Lock lock) {",
            "              if (!lock.tryLock()) {",
            "                // lock failed; take appropriate action",
            "              }",
            "              if (!file.delete()) {",
            "                // file delete failed; take appropriate action",
            "              }",
            "            }",
            "```",
         }
         local result = utils.html_to_markdown_lines(html, "java")
         assert.are.same(expected, result)
      end)

      it("converts java:S899 rule's more info", function()
         local html =
            [[<ul>  <li> <a href="https://wiki.sei.cmu.edu/confluence/x/xzdGBQ">CERT, EXP00-J.</a> - Do not ignore values returned by methods </li>  <li> <a href="https://wiki.sei.cmu.edu/confluence/x/TTZGBQ">CERT, FIO02-J.</a> - Detect and handle file-related errors </li>  <li> CWE - <a href="https://cwe.mitre.org/data/definitions/754">CWE-754 - Improper Check for Unusual Exceptional Conditions</a> </li></ul>]]
         local expected = {
            " - [CERT, EXP00-J.](https://wiki.sei.cmu.edu/confluence/x/xzdGBQ) - Do not ignore values returned by methods",
            " - [CERT, FIO02-J.](https://wiki.sei.cmu.edu/confluence/x/TTZGBQ) - Detect and handle file-related errors",
            " - CWE - [CWE-754 - Improper Check for Unusual Exceptional Conditions](https://cwe.mitre.org/data/definitions/754)",
         }
         local result = utils.html_to_markdown_lines(html, "java")
         assert.are.same(expected, result)
      end)
   end)
end)
