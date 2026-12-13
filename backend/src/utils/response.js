function asyncHandler(fn) {
  return function wrappedHandler(req, res, next) {
    Promise.resolve(fn(req, res, next)).catch(next);
  };
}

function sendData(res, data, status = 200) {
  return res.status(status).json({ data });
}

function sendList(res, data, meta, status = 200) {
  return res.status(status).json({ data, meta });
}

function parsePagination(query = {}, defaultLimit = 20, maxLimit = 50) {
  const rawPage = Number.parseInt(query.page, 10);
  const rawLimit = Number.parseInt(query.limit, 10);

  const page = Number.isFinite(rawPage) && rawPage >= 1 ? rawPage : 1;
  const limit =
    Number.isFinite(rawLimit) && rawLimit >= 1
      ? Math.min(rawLimit, maxLimit)
      : defaultLimit;
  const offset = (page - 1) * limit;

  return { page, limit, offset };
}

function buildPublicUrl(req, storedPath) {
  if (!storedPath) return null;
  const trimmed = String(storedPath).trim();
  if (!trimmed) return null;
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }
  const normalized = trimmed.startsWith('/') ? trimmed : `/${trimmed}`;
  return `${req.protocol}://${req.get('host')}${normalized}`;
}

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function isUuid(value) {
  return typeof value === 'string' && UUID_REGEX.test(value.trim());
}

function charLength(value) {
  return [...String(value)].length;
}

function clampFileName(name, max = 255) {
  const str = String(name || 'berkas');
  const chars = [...str];
  if (chars.length <= max) return str;
  const dot = str.lastIndexOf('.');
  const ext = dot > 0 ? [...str.slice(dot)].slice(0, 20).join('') : '';
  return chars.slice(0, max - [...ext].length).join('') + ext;
}

function inlineDisposition(fileName) {
  const fallback = String(fileName).replace(/[^\x20-\x7e]|["\\]/g, '_');
  return `inline; filename="${fallback}"; filename*=UTF-8''${encodeURIComponent(fileName)}`;
}

module.exports = {
  asyncHandler,
  sendData,
  sendList,
  parsePagination,
  buildPublicUrl,
  isUuid,
  charLength,
  clampFileName,
  inlineDisposition,
};
