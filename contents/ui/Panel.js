.pragma library

const buttons = [
    {key:"post", title:"Открыть пост", icon:"link"},
    {key:"like", title:"Поставить / снять лайк", icon:"favorite"},
    {key:"tags", title:"Теги", icon:"tag"},
    {key:"favorites", title:"Избранное", icon:"bookmarks"},
    {key:"url", title:"Открыть URL", icon:"edit-paste"},
    {key:"menu", title:"Выдвижная панель", icon:"application-menu"},
    {key:"save", title:"Скачать", icon:"document-save"},
    {key:"refresh", title:"Случайная иллюстрация", icon:"view-refresh"},
    {key:"previous", title:"Предыдущая", icon:"go-previous"},
    {key:"next", title:"Следующая", icon:"go-next"},
    {key:"crop", title:"Кадрирование", icon:"transform-crop"},
    {key:"pin", title:"Зафиксировать", icon:"object-unlocked"},
    {key:"audio", title:"Звук", icon:"audio-volume-muted"},
    {key:"history", title:"История", icon:"view-history"},
    {key:"settings", title:"Настройки", icon:"configure"}
];
const pages = buttons.filter(item => ["tags", "favorites", "url", "history"].includes(item.key));
const defaultButtons = "post,like,tags,save,refresh,previous,next,crop,pin,audio,settings";
const defaultPages = "tags";
const overflowOptions = buttons.filter(item => item.key !== "menu");
const defaultOverflow = "history";

function order(text, choices) {
    const keys = new Set((text || "").split(","));
    return Array.from(keys).map(key => choices.find(item => item.key === key)).filter(Boolean);
}

function toolbar(text, hasOverflow) {
    const ordered = order(text, buttons);
    if (hasOverflow && !ordered.some(item => item.key === "menu"))
        ordered.push(buttons.find(item => item.key === "menu"));
    return ordered;
}
