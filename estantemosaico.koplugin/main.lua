local WidgetContainer = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local _ = require("gettext")
-- Traduções conforme o idioma escolhido no KOReader (ver fineko_i18n.lua).
require("fineko_i18n").load(debug.getinfo(1, "S").source:match("@(.*/)"), "fineko")

local Overlay = require("em_overlay")

-- O PluginLoader carrega o módulo uma vez, mas FileManager e ReaderUI instanciam
-- a classe separadamente. Não guardamos flag local: a idempotência fica a cargo
-- de Overlay._applied, e assim o patch é tentado de novo caso o coverbrowser
-- nativo ainda não esteja disponível no primeiro init.

local EstanteMosaico = WidgetContainer:extend{
    name = "estantemosaico",
}

local coverbrowser_warned = false

function EstanteMosaico:init()
    -- Menu só na estante (FileManager), não dentro do leitor.
    if not (self.ui and self.ui.document) and self.ui and self.ui.menu then
        self.ui.menu:registerToMainMenu(self)
    end

    -- Overlay do mosaico (faixa com o título + selo de progresso/conclusão).
    -- Depende do plugin nativo "Cover browser" em modo mosaico. Overlay.apply()
    -- é idempotente e retorna false (permitindo nova tentativa) enquanto o
    -- coverbrowser não estiver carregado/disponível.
    if not Overlay.apply() and not coverbrowser_warned then
        coverbrowser_warned = true
        logger.warn("Estante mosaico: coverbrowser nativo indisponível; "
            .. "ative o plugin 'Cover browser' em modo mosaico.")
    end
end

function EstanteMosaico:refresh()
    -- Reaplica o monkeypatch (idempotente): se a instância do FileManager foi
    -- fechada e reutilizada ao voltar do leitor, o overlay precisa ser refeito.
    Overlay.apply()
    -- Apenas repinta: paintItem/settingOn leem as opções no momento da pintura,
    -- então não é preciso reconstruir os itens (updateItems) para um simples
    -- liga/desliga.
    local fc = self.ui and self.ui.file_chooser
    if fc then
        UIManager:setDirty(fc, "ui")
    end
end

function EstanteMosaico:addToMainMenu(menu_items)
    menu_items.estante_mosaico = {
        text = _("Estante mosaico"),
        sorting_hint = "more_tools",
        sub_item_table = {
            {
                text = _("Faixa central com o título"),
                checked_func = function()
                    return G_reader_settings:nilOrTrue("estantemosaico_band")
                end,
                callback = function()
                    G_reader_settings:flipNilOrTrue("estantemosaico_band")
                    self:refresh()
                end,
            },
            {
                text = _("Selo de progresso/conclusão"),
                checked_func = function()
                    return G_reader_settings:nilOrTrue("estantemosaico_badge")
                end,
                callback = function()
                    G_reader_settings:flipNilOrTrue("estantemosaico_badge")
                    self:refresh()
                end,
            },
        },
    }
end

-- Não restauramos o monkeypatch em onCloseWidget: o KOReader pode fechar e
-- reutilizar a instância do FileManager ao abrir um livro, o que desfaria o
-- overlay da estante até reiniciar. `Overlay.restore()` fica disponível apenas
-- como teardown defensivo/manual (o PluginLoader exige reinício ao desativar).

return EstanteMosaico
