.pragma library

const modernRatings = [
    { key: "g", label: "General" }, { key: "s", label: "Sensitive" },
    { key: "q", label: "Questionable" }, { key: "e", label: "Explicit" }
];
const classicRatings = [
    { key: "s", label: "Safe" }, { key: "q", label: "Questionable" }, { key: "e", label: "Explicit" }
];
const philomenaRatings = [
    { key: "s", label: "Safe" }, { key: "suggestive", label: "Suggestive" },
    { key: "q", label: "Questionable" }, { key: "e", label: "Explicit" },
    { key: "semi-grimdark", label: "Semi-grimdark" }, { key: "grimdark", label: "Grimdark" },
    { key: "grotesque", label: "Grotesque" }
];
const engines = [
    { key: "danbooru", name: "Danbooru API" },
    { key: "moebooru", name: "Moebooru API" },
    { key: "gelbooru", name: "Gelbooru DAPI" },
    { key: "e621", name: "e621 API" },
    { key: "philomena", name: "Philomena API (Derpibooru)" }
];

function engineRatings(engine, classic) {
    if (engine === "philomena")
        return philomenaRatings;
    return engine === "moebooru" || engine === "e621" || classic ? classicRatings : modernRatings;
}

const sites = [
    { name: "Danbooru", key: "danbooru", engine: "danbooru", base: "https://danbooru.donmai.us" },
    { name: "Yande.re", key: "yandere", engine: "moebooru", base: "https://yande.re" },
    { name: "Konachan", key: "konachan", engine: "moebooru", base: "https://konachan.com" },
    { name: "Gelbooru", key: "gelbooru", engine: "gelbooru", base: "https://gelbooru.com" },
    { name: "Safebooru", key: "safebooru", engine: "gelbooru", base: "https://safebooru.org", safeOnly: true, periodSupported: false },
    { name: "AIBooru", key: "aibooru", engine: "danbooru", base: "https://aibooru.online" },
    { name: "e621", key: "e621", engine: "e621", base: "https://e621.net" },
    { name: "e926", key: "e926", engine: "e621", base: "https://e926.net", safeOnly: true },
    { name: "Derpibooru", key: "derpibooru", engine: "philomena", base: "https://derpibooru.org", filterId: 56027 },
    { name: "Danbooru — Shima", key: "danbooru-shima", engine: "danbooru", base: "https://shima.donmai.us" },
    { name: "Danbooru — Sonohara", key: "danbooru-sonohara", engine: "danbooru", base: "https://sonohara.donmai.us" },
    { name: "Danbooru — Hijiribe", key: "danbooru-hijiribe", engine: "danbooru", base: "https://hijiribe.donmai.us" },
    { name: "Danbooru — Saitou", key: "danbooru-saitou", engine: "danbooru", base: "https://saitou.donmai.us" },
    { name: "Danbooru — Kagamihara", key: "danbooru-kagamihara", engine: "danbooru", base: "https://kagamihara.donmai.us" },
    { name: "Danbooru — Safebooru", key: "danbooru-safe", engine: "danbooru", base: "https://safebooru.donmai.us", safeOnly: true },
    { name: "Danbooru — donmai.moe", key: "danbooru-moe", engine: "danbooru", base: "https://donmai.moe", safeOnly: true }
];

function sourceRecords(serialized) {
    try {
        const records = JSON.parse(serialized || "[]");
        return Array.isArray(records) ? records.filter(record => record && typeof record.key === "string") : [];
    } catch (error) {
        return [];
    }
}

function normalizeBase(value) {
    let url = String(value || "").trim();
    if (!url)
        return "";
    if (!/^https?:\/\//i.test(url))
        url = "https://" + url;
    const match = /^(https?:\/\/[a-z0-9.-]+(?::[0-9]+)?)(\/[^?#\s]*)?/i.exec(url);
    if (!match || !/^[/?#]?$/.test(url.charAt(match[0].length)))
        return "";
    const path = (match[2] || "").replace(/\/(?:index\.php|posts?(?:\.json)?)(?:\/.*)?$/i, "").replace(/\/+$/, "");
    return match[1] + path;
}

function sourceList(serialized, includeDrafts) {
    const records = sourceRecords(serialized);
    const customs = records.filter(record => /^custom-[a-z0-9-]+$/.test(record.key));
    const list = sites.concat(customs).map(preset => {
        const record = records.find(item => item.key === preset.key) || {};
        const base = normalizeBase(preset.base);
        const engine = preset.engine;
        const ratings = engineRatings(engine, !!preset.classicRatings);
        return Object.assign({}, preset, {
            name: preset.name || "Новый сайт", base: base, engine: engine,
            login: String(record.login || ""), apiKey: String(record.apiKey || ""),
            ratings: preset.safeOnly ? ratings.slice(0, 1) : ratings,
            periodSupported: preset.periodSupported !== false && !/^https?:\/\/(?:www\.)?safebooru\.org(?:\/|$)/i.test(base)
        });
    });
    return includeDrafts ? list : list.filter(site => site.base && engines.some(engine => engine.key === site.engine));
}

function selectedSource(serialized, key, legacyIndex) {
    const list = sourceList(serialized, false);
    return list.find(site => site.key === key) || list[legacyIndex] || list[0];
}

function guessEngine(base) {
    if (/derpibooru|trixiebooru|ponybooru|furbooru|philomena/i.test(base))
        return "philomena";
    if (/gelbooru|safebooru\.org|rule34\.xxx/i.test(base))
        return "gelbooru";
    if (/yande\.re|konachan|moebooru/i.test(base))
        return "moebooru";
    if (/e621\.net|e926\.net/i.test(base))
        return "e621";
    return "danbooru";
}

function requestBase(site, rating) {
    return site.key === "danbooru" && rating === "g" && !site.apiKey ? "https://donmai.moe" : site.base;
}

function credentialsQuery(site) {
    if (site.engine !== "gelbooru" || !site.apiKey || !site.login || !site.base.startsWith("https://"))
        return "";
    return "&user_id=" + encodeURIComponent(site.login) + "&api_key=" + encodeURIComponent(site.apiKey);
}

function siteRating(site, rating) {
    if (site.engine === "philomena")
        return ({s:"safe", q:"questionable", e:"explicit"})[rating] || rating;
    return site.engine === "gelbooru" && !site.classicRatings
        ? ({g:"general", s:"sensitive", q:"questionable", e:"explicit"})[rating] : rating;
}

function normalizedRating(value) {
    return ({general:"g", sensitive:"s", safe:"s", questionable:"q", explicit:"e"})[value] || value;
}

function postUrl(site, id, rating) {
    const base = requestBase(site, rating);
    if (site.engine === "philomena")
        return base + "/images/" + id;
    if (site.engine === "gelbooru")
        return base + "/index.php?page=post&s=view&id=" + id;
    return base + (site.engine === "moebooru" ? "/post/show/" : "/posts/") + id;
}

function postList(response) {
    if (Array.isArray(response))
        return response;
    if (response && Array.isArray(response.post))
        return response.post;
    if (response && Array.isArray(response.images))
        return response.images;
    if (response && Array.isArray(response.posts))
        return response.posts;
    return null;
}

function mediaUrl(site, url) {
    if (typeof url !== "string" || !url)
        return null;
    if (url.startsWith("//"))
        return site.base.split(":")[0] + ":" + url;
    if (url.startsWith("/"))
        return /^(https?:\/\/[^/]+)/i.exec(site.base)[1] + url;
    if (!/^https?:\/\//i.test(url))
        return site.base + "/" + url;
    return url;
}

function normalizePost(post, site) {
    if (!post)
        return null;
    if (site.engine === "danbooru" || site.engine === "moebooru")
        return post;
    if (site.engine === "philomena") {
        const tags = Array.isArray(post.tags) ? post.tags : [];
        const rating = philomenaRatings.slice().reverse().find(option => tags.includes(siteRating(site, option.key)));
        const representations = post.representations || {};
        return {
            id: Number(post.id), rating: rating ? rating.key : "", score: post.score,
            created_at: post.created_at, tags: tags, file_url: representations.full || post.view_url,
            large_file_url: representations.large, file_size: post.size,
            is_deleted: !!post.deletion_reason || !!post.duplicate_of, is_banned: false,
            status: "active"
        };
    }
    if (site.engine === "gelbooru") {
        return {
            id: Number(post.id), rating: normalizedRating(post.rating),
            score: post.score === null || post.score === undefined ? null : Number(post.score),
            created_at: post.created_at || null,
            tag_string: post.tags, file_url: post.file_url, large_file_url: post.sample_url,
            file_size: post.file_size, is_deleted: post.status === "deleted", is_banned: false,
            status: post.status || "active"
        };
    }
    const files = post.files || {};
    const file = post.file || {};
    const original = files.original || {};
    const sample = files.sample || post.sample || {};
    const stats = post.stats || {};
    const score = stats.score || post.score || {};
    return {
        id: Number(post.id), rating: post.rating, score: score.total, created_at: post.created_at,
        tag_string: Array.isArray(post.tags) ? post.tags.join(" ")
            : Object.keys(post.tags || {}).map(key => (post.tags[key] || []).join(" ")).join(" "),
        file_url: original.url || file.url, large_file_url: sample.webp || sample.jpg || sample.url,
        file_size: files.meta ? files.meta.size : file.size,
        is_deleted: !!(post.flags && post.flags.deleted), is_banned: false, status: "active"
    };
}

function checkedRatings(site, selection, legacyRating) {
    const keys = (selection || legacyRating || "").split(",");
    const matches = site.ratings.map(option => option.key).filter(key => keys.includes(key));
    return matches.length ? matches : [site.ratings[0].key];
}

const fields = "id,rating,score,fav_count,image_width,image_height,created_at,tag_string,tag_string_artist,tag_string_copyright,tag_string_character,tag_string_general,tag_string_meta,large_file_url,file_url,file_size,is_deleted,is_banned";
const maxImageBytes = 10 * 1024 * 1024;

function parseTags(text, site) {
    if (site && site.engine === "philomena") {
        const tags = text.toLowerCase().split(",").map(tag => tag.trim()).filter(Boolean);
        if (tags.some(tag => !/^-?[^~*<>|=,()"]+$/.test(tag) || /^(?:score|created_at|rating)(?:[.:]|$)/.test(tag.replace(/^-/, ""))))
            return null;
        return Array.from(new Set(tags));
    }
    const tags = text.trim().toLowerCase().split(/[\s,]+/).filter(Boolean);
    if (tags.some(tag => !/^-?[^~:*<>|=\s,-][^~:*<>|=\s,]*$/.test(tag)))
        return null;
    return Array.from(new Set(tags));
}

function scoreFilter(mode, limit) {
    if ((mode !== 1 && mode !== 2) || !Number.isSafeInteger(limit))
        return null;
    return { above: mode === 1, limit: limit };
}

function matchesScore(score, filter) {
    return !filter || (Number.isSafeInteger(score)
        && (filter.above ? score > filter.limit : score < filter.limit));
}

function periodCutoff(period, now) {
    if (period < 1 || period > 4)
        return null;
    const cutoff = new Date(now);
    if (period <= 2) {
        cutoff.setUTCDate(cutoff.getUTCDate() - (period === 1 ? 1 : 7));
    } else {
        const day = cutoff.getUTCDate();
        cutoff.setUTCDate(1);
        cutoff.setUTCMonth(cutoff.getUTCMonth() - (period === 3 ? 1 : 12));
        const lastDay = new Date(Date.UTC(cutoff.getUTCFullYear(), cutoff.getUTCMonth() + 1, 0)).getUTCDate();
        cutoff.setUTCDate(Math.min(day, lastDay));
    }
    return cutoff.getTime();
}

function addPeriod(queryTags, cutoff, danbooru, sampleDay) {
    if (cutoff === null)
        return;
    if (danbooru) {
        queryTags.push("date:>=" + new Date(cutoff).toISOString());
    } else if (sampleDay) {
        // Moebooru's random ordering can return nothing on a narrow date search.
        // Pick a date in the window, then let the widget choose among its posts.
        const sample = cutoff + Math.random() * Math.max(0, Date.now() - cutoff);
        const day = new Date(sample).toISOString().slice(0, 10);
        const nextDay = new Date(sample + 86400000).toISOString().slice(0, 10);
        queryTags.push("date:" + day + ".." + nextDay);
    } else {
        const day = new Date(cutoff - 86400000).toISOString().slice(0, 10);
        queryTags.push("date:>=" + day);
    }
}

function matchesPeriod(created, cutoff) {
    if (cutoff === null)
        return true;
    const timestamp = typeof created === "number" ? created * 1000 : Date.parse(created);
    return Number.isFinite(timestamp) && timestamp >= cutoff;
}

function mediaKind(url) {
    if (typeof url !== "string")
        return "";
    url = url.split(/[?#]/)[0];
    if (/\.gif$/i.test(url))
        return "gif";
    if (/\.(?:mp4|webm)$/i.test(url))
        return "video";
    return /\.(?:jpg|jpeg|png|webp)$/i.test(url) ? "image" : "";
}

const mediaTypes = [
    { key: "image", bit: 1, label: "Картинки" },
    { key: "gif", bit: 2, label: "GIF" },
    { key: "video", bit: 4, label: "Видео" }
];

function savedMediaSelection(selection, format, oldMode, oldVideosEnabled) {
    if (selection >= 1 && selection <= 7)
        return selection;
    if (format >= 0 && format <= 4)
        return [7, 6, 1, 4, 2][format];
    if (oldMode === 2)
        return 1;
    if (oldMode === 1)
        return oldVideosEnabled ? 6 : 2;
    return oldVideosEnabled ? 7 : 3;
}

function acceptsMedia(kind, selection) {
    const type = mediaTypes.find(option => option.key === kind);
    return !!type && (selection & type.bit) !== 0;
}

function playbackKind(file) {
    return file.kind === "video" && file.hasAudio === false ? "gif" : file.kind;
}

function addMediaSearch(tags, danbooru, selection) {
    if (!danbooru || (selection & 1))
        return;
    if (selection === 4)
        tags.push("filetype:mp4,webm");
    else
        tags.push("filetype:gif,mp4,webm");
}

function apiUrl(site, tags, page, limit, rating, randomSingle) {
    if (site.engine === "philomena") {
        const search = tags.filter(tag => !tag.startsWith("rating:")).concat(siteRating(site, rating));
        return philomenaUrl(site, search, page, limit, randomSingle ? "random" : "created_at");
    }
    const params = "tags=" + encodeURIComponent(tags.join(" ")) + "&limit=" + limit;
    const base = requestBase(site, rating);
    if (site.engine === "gelbooru")
        return base + "/index.php?page=dapi&s=post&q=index&json=1&pid=" + Math.max(0, Number(page) - 1)
            + "&" + params + credentialsQuery(site);
    if (site.engine === "moebooru")
        return base + "/post.json?" + params + "&page=" + page;
    if (site.engine === "e621")
        return base + "/posts.json?" + params + "&page=" + page;
    return base + (randomSingle ? "/posts/random.json?" : "/posts.json?")
        + params + "&page=" + page + "&only=" + fields;
}

function philomenaUrl(site, tags, page, limit, sort, ascending) {
    let url = site.base + "/api/v1/json/search/images?q=" + encodeURIComponent(tags.join(","))
        + "&page=" + page + "&per_page=" + limit + "&sf=" + sort + "&sd=" + (ascending ? "asc" : "desc");
    if (site.filterId)
        url += "&filter_id=" + site.filterId;
    if (site.apiKey && site.base.startsWith("https://"))
        url += "&key=" + encodeURIComponent(site.apiKey);
    return url;
}

function philomenaTags(site, rating, tags, filter, cutoff) {
    const search = tags.concat(siteRating(site, rating));
    if (filter)
        search.push("score." + (filter.above ? "gt:" : "lt:") + filter.limit);
    if (cutoff !== null)
        search.push("created_at.gte:" + new Date(cutoff).toISOString().slice(0, 10));
    return search;
}

function postsUrl(site, rating, tags, beforeId, filter, cutoff, attempt, mediaSelection) {
    if (site.engine === "philomena")
        return philomenaUrl(site, philomenaTags(site, rating, tags, filter, cutoff), 1, 50, "random");
    const danbooru = site.engine === "danbooru";
    const useList = danbooru && tags.length > 2;
    const search = (danbooru ? tags.slice(0, 2) : tags.slice()).concat("rating:" + siteRating(site, rating));
    if (filter)
        search.push("score:" + (filter.above ? ">" : "<") + filter.limit);
    addMediaSearch(search, danbooru, mediaSelection);
    if (site.engine === "gelbooru") {
        if (cutoff !== null)
            search.push("date:>=" + new Date(cutoff - 86400000).toISOString().slice(0, 10));
        search.push("sort:random");
    } else {
        addPeriod(search, cutoff, danbooru, attempt < 3);
        if (!danbooru && (site.engine === "e621" || cutoff === null))
            search.push("order:random");
    }
    const page = useList && beforeId ? "b" + beforeId : 1;
    return apiUrl(site, search, page, useList ? 80 : 50, rating, danbooru && !useList);
}

const browsePageSize = 50;

function browseOrders(engine) {
    const gel = engine === "gelbooru";
    const pony = engine === "philomena";
    const moe = engine === "moebooru";
    const options = [];
    function add(key, label, query, ascending) {
        options.push({ key: key, label: label, query: query, ascending: !!ascending });
    }
    add("newest", "Сначала новые", pony ? "first_seen_at" : "");
    add("oldest", "Сначала старые", pony ? "first_seen_at" : gel ? "sort:id:asc" : "order:id", true);
    add("score", "Оценка по убыванию", pony ? "score" : gel ? "sort:score:desc" : "order:score");
    add("score_asc", "Оценка по возрастанию", pony ? "score" : gel ? "sort:score:asc" : "order:score_asc", true);
    if (!gel && !moe)
        add("favorites", "Чаще в избранном", pony ? "faves" : "order:favcount");
    if (gel || pony) {
        add("width", "По ширине ↓", pony ? "width" : "sort:width:desc");
        add("height", "По высоте ↓", pony ? "height" : "sort:height:desc");
    } else {
        add("pixels", "Больше пикселей", "order:mpixels");
    }
    if (!gel && !moe && !pony)
        add("size", "Сначала крупные файлы", "order:filesize");
    return options;
}

function selectedOrder(orders, key, mode) {
    // In 1.1 mode 2 combined browsing and descending score.
    const selected = key || (mode === 2 ? "score" : "newest");
    return orders.find(order => order.key === selected) || orders[0];
}

// Compare the heads of separate rating searches using the site's sort field.
function browseValue(post, order) {
    const file = post.files?.meta ?? post.file ?? {};
    switch (order.key) {
    case "newest":
    case "oldest":
        return post.first_seen_at ? Date.parse(post.first_seen_at) : Number(post.id);
    case "score":
    case "score_asc":
        return Number(post.stats?.score?.total ?? post.score?.total ?? post.score);
    case "favorites":
        return Number(post.faves ?? post.fav_count ?? post.stats?.fav_count);
    case "width": return Number(post.width);
    case "height": return Number(post.height);
    case "pixels":
        return (post.image_width ?? post.width ?? file.width) * (post.image_height ?? post.height ?? file.height);
    case "size": return Number(post.file_size ?? file.size);
    }
}

function browseUrl(site, stream, tags, filter, order, cutoff, mediaSelection) {
    if (site.engine === "philomena")
        return philomenaUrl(site, philomenaTags(site, stream.rating, tags, filter, cutoff),
                            stream.page, browsePageSize, order.query, order.ascending);
    const danbooru = site.engine === "danbooru";
    const narrowTag = tags.find(tag => !tag.startsWith("-") && !["1girl", "1boy", "solo"].includes(tag));
    const queryTags = danbooru && order.query ? (narrowTag ? [narrowTag] : tags.slice(0, 1))
                                        : danbooru ? tags.slice(0, 2) : tags.slice();
    queryTags.push("rating:" + siteRating(site, stream.rating));
    if (filter)
        queryTags.push("score:" + (filter.above ? ">" : "<") + filter.limit);
    addMediaSearch(queryTags, danbooru, mediaSelection);
    if (site.engine === "gelbooru") {
        if (cutoff !== null)
            queryTags.push("date:>=" + new Date(cutoff - 86400000).toISOString().slice(0, 10));
    } else {
        addPeriod(queryTags, cutoff, danbooru, false);
    }
    if (order.query)
        queryTags.push(order.query);
    const cursor = (danbooru || site.engine === "e621") && order.key === "newest" && stream.cursor;
    const page = cursor ? "b" + stream.cursor : stream.page;
    return apiUrl(site, queryTags, page, browsePageSize, stream.rating, false);
}

function firstBrowseStream(streams, order) {
    let first = null;
    for (const stream of streams) {
        if (!stream.items.length)
            continue;
        const post = stream.items[0];
        const best = first ? first.items[0] : null;
        if (!best || (order.ascending ? post.sortValue < best.sortValue : post.sortValue > best.sortValue))
            first = stream;
    }
    return first;
}

function permittedImage(url) {
    return typeof url === "string" && /^https?:\/\/[^/?#@\s]+\/[^#\s]+$/i.test(url) && mediaKind(url) !== "";
}

function postTags(post, site) {
    if (!post)
        return [];
    if (site.engine === "philomena")
        return post.tags.filter(tag => typeof tag === "string" && tag.length);
    const text = site.engine === "moebooru" ? post.tags : post.tag_string;
    return typeof text === "string" ? text.split(/\s+/).filter(Boolean) : [];
}

const tagGroups = [
    {key: "artist", title: "Artist", color: "#ff797d", light: "#b92132"},
    {key: "copyright", title: "Copyright", color: "#ce9bff", light: "#7b32ad"},
    {key: "character", title: "Character", color: "#68de98", light: "#157339"},
    {key: "species", title: "Species", color: "#ffac74", light: "#a84c18"},
    {key: "general", title: "General", color: "#55c7ff", light: "#006298"},
    {key: "meta", title: "Meta", color: "#ffd578", light: "#805800"},
    {key: "lore", title: "Lore", color: "#64dacf", light: "#006e67"},
    {key: "other", title: "Other", color: "#bdc5d5", light: "#505967"}
];

function postCategories(raw, site) {
    const categories = {};
    if (!raw)
        return categories;
    const structured = site.engine === "e621" && raw.tags && !Array.isArray(raw.tags) ? raw.tags : {};
    for (const group of tagGroups) {
        const value = raw["tag_string_" + group.key] || structured[group.key];
        const tags = typeof value === "string" ? value.split(/\s+/) : value;
        if (Array.isArray(tags) && tags.length)
            categories[group.key] = tags.filter(Boolean);
    }
    if (site.engine === "moebooru" && raw.tags && raw.tag_types) {
        for (const tag of raw.tags.split(/\s+/)) {
            const type = raw.tag_types[tag];
            if (tag && typeof type === "string" && tagGroups.some(group => group.key === type))
                (categories[type] || (categories[type] = [])).push(tag);
        }
    }
    if (site.engine === "philomena" && Array.isArray(raw.tags))
        categories.artist = raw.tags.filter(tag => tag.startsWith("artist:"));
    return categories;
}

function groupedTags(tags, categories, filter) {
    const query = filter.toLowerCase().trim().replace(/_/g, " ");
    const remaining = new Set(tags.filter(tag => tag.toLowerCase().replace(/_/g, " ").includes(query)));
    const rows = [];
    for (const group of tagGroups) {
        const members = group.key === "other" ? Array.from(remaining) : (categories[group.key] || []);
        const items = members.filter(tag => remaining.delete(tag));
        if (items.length)
            rows.push(...items.map(tag => ({ tag: tag, category: group.title, darkColor: group.color, lightColor: group.light })));
    }
    return rows;
}

function selectPost(rawPost, site, rating, previousId, wantedTags, filter, cutoff, mediaSelection) {
    const post = normalizePost(rawPost, site);
    if (!post || post.rating !== rating || !Number.isSafeInteger(post.id)
        || post.id <= 0 || post.id === previousId || !matchesScore(post.score, filter)
        || !matchesPeriod(post.created_at, cutoff))
        return null;
    const moebooru = site.engine === "moebooru";
    if (moebooru ? post.status !== "active" : post.is_deleted !== false || post.is_banned !== false)
        return null;
    const tags = new Set(postTags(post, site));
    if (!tags.size)
        return null;
    if (tags.has("photo") || tags.has("cosplay_photo") || wantedTags.some(tag =>
        tag.startsWith("-") ? tags.has(tag.slice(1)) : !tags.has(tag)))
        return null;

    const fileUrl = mediaUrl(site, post.file_url);
    const sampleUrl = mediaUrl(site, moebooru ? post.sample_url : post.large_file_url);
    const kind = mediaKind(fileUrl) || mediaKind(sampleUrl);
    const couldBeSilentVideo = kind === "video" && acceptsMedia("gif", mediaSelection);
    if (!acceptsMedia(kind, mediaSelection) && !couldBeSilentVideo)
        return null;
    const maxBytes = kind === "image" ? maxImageBytes : 64 * 1024 * 1024;
    const originalFits = !Number.isSafeInteger(post.file_size) || post.file_size <= maxBytes;
    const original = originalFits ? fileUrl : null;
    const sample = sampleUrl !== fileUrl ? sampleUrl : null;
    const images = [original, sample].filter(url => permittedImage(url) && mediaKind(url) === kind);
    return images.length ? { id: post.id, score: post.score || 0, tags: Array.from(tags), categories: postCategories(rawPost, site), site: site.key, kind: kind, sourceBase: site.base, images: images, url: postUrl(site, post.id, rating) } : null;
}

function directUrl(value) {
    return typeof value === "string" && /^https?:\/\/[^/?#@\s]+\/[^#\s]*$/i.test(value);
}

function savedPost(post) {
    return {id: post.id, site: post.site, kind: post.kind, file: post.displayUrl,
            tags: post.tags || [], categories: post.categories || {}, direct: !!post.direct};
}

function samePost(a, b) {
    return a.direct ? b.direct && a.file === b.file : a.site === b.site && a.id === b.id;
}

function recentPosts(value) {
    return readFavorites(value).filter(post => !post.direct).slice(0, 10);
}

function readFavorites(value) {
    try {
        const list = JSON.parse(value);
        return Array.isArray(list) ? list.filter(post => post && typeof post.site === "string"
            && Number.isSafeInteger(post.id) && post.id > 0
            && (post.direct ? directUrl(post.file) : permittedImage(post.file))) : [];
    } catch (error) {
        return [];
    }
}

function removeSearchTag(text, tag, source) {
    const tags = parseTags(text, source);
    if (!tags)
        return text;
    return tags.filter(item => item !== tag).join(source.engine === "philomena" ? ", " : " ");
}

function tagSelection(text, tag, source, exclude) {
    const tags = parseTags(text, source);
    const parsed = parseTags(tag, source);
    if (!tags || !parsed || parsed.length !== 1 || parsed[0].startsWith("-"))
        return null;
    tag = parsed[0];
    const updated = tags.filter(item => item !== tag && item !== "-" + tag);
    const term = exclude ? "-" + tag : tag;
    if (!tags.includes(term))
        updated.push(term);
    return updated.join(source.engine === "philomena" ? ", " : " ");
}


function folderUrl(path) {
    return "file://" + path.split("/").map(part => encodeURIComponent(part)).join("/");
}
