vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("my.lsp", {}),
    callback = function(args)
        require("mappings").set_lsp_keymappings()
        local client = assert(vim.lsp.get_client_by_id(args.data.client_id))

        if client:supports_method("textDocument/inlayHints") then
            vim.lsp.inlay_hint.enable(true)
        end
    end,
})

-- Setup default config for specified servers
local servers_to_enable = {
    "ansiblels",
    "cooklang",
    "emmet_ls",
    "gopls",
    "harper_ls",
    "just",
    "kcl",
    "ltex",
    "lua_ls",
    "marksman",
    "nil_ls",
    "nixd",
    "pylsp",
    "rumdl",
    "taplo",
    "terraformls",
    "tflint",
    "ts_ls",
    "ty",
    "yamlls",
}

for _, server in pairs(servers_to_enable) do
    vim.lsp.enable(server)
end

vim.lsp.config("harper_ls", {
    settings = {
        ["harper-ls"] = {
            fileDictPath = vim.fn.getcwd() .. "dict.txt",
        },
    },
    filetypes = { "quarto" },
})

vim.lsp.config("nixd", {
    settings = {
        nixd = {
            formatting = {
                command = { "alejandra" },
            },
            options = {
                nixos = {
                    expr = '(builtins.getFlake ("git+file://" + toString ./.)).nixosConfigurations.k-on.options',
                },
                home_manager = {
                    expr = '(builtins.getFlake ("git+file://" + toString ./.)).homeConfigurations."ruixi@k-on".options',
                },
            },
        },
    },
})
vim.lsp.config("ltex", {
    settings = {
        ltex = {
            language = "en-GB",
            additionalRules = {
                languageModel = "~/.share/models/ngrams/",
            },
        },
    },
})

vim.lsp.config("marksman", {
    filetypes = { "markdown", "quarto" },
    root_markers = { { ".marksman.toml", "_quarto.yml" }, ".git" },
})

-- Needs: python-lsp-server python-lsp-ruff pylsp-rope pylsp-mypy (rope_* are built in, needs `rope`)
vim.lsp.config("pylsp", {
    settings = {
        pylsp = {
            plugins = {
                -- Ruff replaces the default linters and formatters
                ruff = { enabled = true, formatEnabled = true },
                pycodestyle = { enabled = false },
                pyflakes = { enabled = false },
                mccabe = { enabled = false },
                autopep8 = { enabled = false },
                yapf = { enabled = false },
                -- Rope: refactoring code actions come from pylsp-rope
                rope_autoimport = { enabled = true, completions = { enabled = true } },
                rope_completion = { enabled = true },
		-- disable type-checking
                pylsp_mypy = { enabled = false, live_mode = false },
            },
        },
    },
})

vim.lsp.config("lua_ls", {
    settings = {
        Lua = {
            runtime = {
                -- Tell the language server which version of Lua you're using (most likely LuaJIT in the case of Neovim)
                version = "LuaJIT",
            },
            diagnostics = {
                -- Get the language server to recognize the `vim` global
                globals = { "vim" },
            },
            hint = {
                enable = true,
            },
            completion = {
                callSnippets = "Replace",
                keywordSnippet = "Replace",
            },
            workspace = {
                -- Make the server aware of Neovim runtime files
                library = vim.api.nvim_get_runtime_file("", true),
            },
            -- Do not send telemetry data containing a randomized but unique identifier
            telemetry = {
                enable = false,
            },
            -- Disable builtin formatter
            format = {
                enable = false,
            },
        },
    },
})

vim.lsp.config("yamlls", {
    settings = {
        yaml = {
            format = {
                enable = false,
            },
            validate = {
                enable = true,
            },
            completion = {
                enable = true,
            },
            hover = {
                enable = true,
            },
            schemaStore = {
                enable = true,
            },
            schemas = {
                ["https://json.schemastore.org/kustomization.json"] = "kustomization.{yml,yaml}",
                ["https://json.schemastore.org/github-workflow.json"] = "/.github/workflows/*",
                ["https://json.schemastore.org/helm-chart.json"] = "Chart.{yml,yaml}",
            },
        },
        redhat = {
            telemetry = {
                enable = false,
            },
        },
    },
})

vim.lsp.config("cooklang", {
    cmd = { "cook", "lsp" },
    filetypes = { "cook" },
    root_markers = { ".git", "config" },
    settings = {},
})
