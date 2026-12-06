/**
 * Pembungkus fungsi async Express agar error otomatis diteruskan ke error middleware.
 */
function asyncHandler(fn) {
  return function wrappedHandler(req, res, next) {
    Promise.resolve(fn(req, res, next)).catch(next);
  };
}

/**
 * Mengirim respons sukses item tunggal: {"data": ...}
 */
function sendData(res, data, status = 200) {
  return res.status(status).json({ data });
}

/**
 * Mengirim respons sukses daftar berpaginasi: {"data": [...], "meta": {...}}
 */
function sendList(res, data, meta, status = 200) {
  return res.status(status).json({ data, meta });
}

/**
 * Membaca parameter paginasi ?page=1&limit=20 (bawaan 20, maksimal 50).
 */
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

/**
 * Membangun URL publik lengkap berdasarkan host permintaan saat ini.
 * Penting agar URL gambar otomatis cocok baik diakses lewat:
 * - http://localhost:3000 (Postman / Web Admin)
 * - http://10.0.2.2:3000 (Emulator Android)
 * - http://192.168.x.x:3000 (HP Android fisik satu Wi-Fi)
 */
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

module.exports = {
  asyncHandler,
  sendData,
  sendList,
  parsePagination,
  buildPublicUrl,
  isUuid,
};
