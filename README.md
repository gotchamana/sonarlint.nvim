<script src="https://liberapay.com/schrieveslaach/widgets/button.js"></script>

<noscript><a href="https://liberapay.com/schrieveslaach/donate"><img alt="Donate using Liberapay" src="https://liberapay.com/assets/widgets/donate.svg"></a></noscript>

# sonarlint.nvim

Extensions for the built-in [Language Server Protocol][1] support in
[Neovim][2] (>= 0.8.0) for [sonarlint-language-server][3] (>= 2.16.0.65434).

![Demo of sonarlint.nvim on sonarlint-language-server itself](doc/demo.gif)

# Required Third Party Plugins:

For certain features, e.g. Connected Mode, sonarlint-language-server needs to
gather information about source code management (SCM). Therefore,
sonarlint.nvim gathers this information via [gitsigns][gitsigns] plugin. If
there is no gitsigns installed, sonarlint.nvim assumes that there is no SCM
provider.

# Warning :warning:

This repository is a work in progress and the API is likely to change.

# Install sonarlint-ls

## Manual installation

You can install the sonarlint-ls by extracting it from the [sonarlint-vscode plugin](https://github.com/SonarSource/sonarlint-vscode). Head over to the [releases](https://github.com/SonarSource/sonarlint-vscode/releases) and download the latest `*.vsix` file. As it is a ZIP file, it contains the `sonarlint-ls.jar` and all available analyzers. Extract these JAR files from the `extension/server/` and `extension/analyzers/`, and configure `sonarlint.nvim` according to the [setup section](#setup).

## mason.nvim

If you are using [`mason.nvim`](https://github.com/williamboman/mason.nvim) you can simply do `:MasonInstall sonarlint-language-server`. See below for setup instructions when using this method.

# <a name="setup"></a>Setup

:warning: Make sure that you configure sonarlint.nvim after [lspconfig](https://github.com/neovim/nvim-lspconfig).

```lua
local lspconfig = require("lspconfig")

-- do stuff with lspconfig

require("sonarlint").setup({
   -- …
})
```

## For manual installation

```lua
require("sonarlint").setup({
   server = {
      cmd = {
         "java",
         "-jar",
         "sonarlint-language-server-VERSION.jar",
         -- Ensure that sonarlint-language-server uses stdio channel
         "-stdio",
         "-analyzers",
         "path/to/analyzer1.jar",
         "path/to/analyzer2.jar",
         "path/to/analyzer3.jar",
      },
   },
   filetypes = {
      -- Tested and working
      "cs",
      "dockerfile",
      "python",
      "cpp",
      "java",
   },
})
```

## For installation via mason.nvim

```lua
require("sonarlint").setup({
   server = {
      cmd = {
         "sonarlint-language-server",
         -- Ensure that sonarlint-language-server uses stdio channel
         "-stdio",
         "-analyzers",
         -- paths to the analyzers you need, using those for python and java in this example
         vim.fn.expand("$MASON/share/sonarlint-analyzers/sonarpython.jar"),
         vim.fn.expand("$MASON/share/sonarlint-analyzers/sonarcfamily.jar"),
         vim.fn.expand("$MASON/share/sonarlint-analyzers/sonarjava.jar"),
      },
   },
   filetypes = {
      -- Tested and working
      "cs",
      "dockerfile",
      "python",
      "cpp",
      "java",
   },
})
```
# Settings

## Connected mode

The plugin supports running in connected mode. In this case, rules settings will
be overridden by the server settings, and sonar may be able to provide better
diagnostics. Read more about connected mode [here][Connected-mode].
Plugin settings must be set (in addition to settings
above) like below. You can always see the latest configuration schema in the
[vscode extension][vscode-package-json] (commit+anchor link).

```lua
require("sonarlint").setup({
   connected = {
      -- client_id is the ID of the Sonar LSP
      -- url is the url it wants to connect to
      get_credentials = function(client_id, url)
         -- This must return a string (User token)
         -- This is the default function. You can just set the environment variable.
         return vim.fn.getenv("SONAR_TOKEN")
      end,
   },
   server = {
      settings = {
         sonarlint = {
            connectedMode = {
               connections = {
                  sonarqube = {
                     {
                        connectionId = "<server id to use in projects>",
                        -- this is the url that will go into get_credentials
                        serverUrl = "https://<sq-domain.yourcompany.com>",
                        disableNotifications = false,
                     },
                  },
                  sonarcloud = {
                     {
                        connectionId = "<server id to use in projects>",
                        region = "US", -- or EU
                        organizationKey = "<organization key from sonarcloud>",
                        disableNotifications = false,
                     },
                  },
               },
            },
         },
      },

      before_init = function(params, config)
         -- Your personal configuration needs to provide a mapping of root folders and project keys
         --
         -- In the future a integration with https://github.com/folke/neoconf.nvim or some similar
         -- plugin, might be worthwhile.
         local project_root_and_ids = {
            ["/path/to/project/root"] = "<project key you to take from sonarqube>",
            -- … further mappings …
         }

         config.settings.sonarlint.connectedMode.project = {
            connectionId = "<server id from above>",
            projectKey = project_root_and_ids[params.rootPath],
         }
      end,
   },
})
```

## Compilation Database for C/C++

Analyzing C/C++ projects requires providing a [Compilation Database
file][Compilation-Database] (see also [here][SonarSource-Compilation-Database].
Therefore, sonarlint.nvim tries to find the [Compilation
Database][Compilation-Database] automatically within your workspace. If that
doesn't work, you can provide it manually.

```lua
require("sonarlint").setup({
   server = {
      cmd = {
         -- …
      },
      settings = {
         sonarlint = {
            pathToCompileCommands = "insert your path here",
         },
      },
   },
})
```

## C#

Analyzing C# projects requires some additional `init_options`:

```lua
require("sonarlint").setup({
   server = {
      cmd = {
         -- …
      },
      init_options = {
         omnisharpDirectory = vim.fn.expand("$MASON/packages/sonarlint-language-server/extension/omnisharp"),
         csharpOssPath = vim.fn.expand("$MASON/share/sonarlint-analyzers/sonarcsharp.jar"),
         csharpEnterprisePath = vim.fn.expand("$MASON/share/sonarlint-analyzers/csharpenterprise.jar"),
      },
   },
   filetypes = {
      "cs",
      -- …
   },
})
```

## Rules

Rules can be configured, e.g. by turning them on or off, with the following
configuration. Please note that `rules = {}` deactivates all rules.

```lua
require("sonarlint").setup({
   server = {
      cmd = {
         -- …
      },
      settings = {
         sonarlint = {
            rules = {
               ["typescript:S101"] = { level = "on", parameters = { format = "^[A-Z][a-zA-Z0-9]*$" } },
               ["typescript:S103"] = { level = "on", parameters = { maximumLineLength = 180 } },
               ["typescript:S106"] = { level = "on" },
               ["typescript:S107"] = { level = "on", parameters = { maximumFunctionParameters = 7 } },
            },
         },
      },
   },
})
```

[1]: https://microsoft.github.io/language-server-protocol/
[2]: https://neovim.io/
[3]: https://github.com/SonarSource/sonarlint-language-server
[gitsigns]: https://github.com/lewis6991/gitsigns.nvim
[SonarSource-Compilation-Database]: https://www.sonarsource.com/blog/alternative-way-to-configure-c-and-cpp-analysis/
[Compilation-Database]: https://clang.llvm.org/docs/JSONCompilationDatabase.html
[Connected-mode]: https://docs.sonarsource.com/sonarqube-for-ide/vs-code/team-features/connected-mode-setup/
[vscode-package-json]: https://github.com/SonarSource/sonarlint-vscode/blob/06b1ec1764dc1bf921411a57476fa6672c918a03/package.json#L103
