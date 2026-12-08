const multer = require('multer');
const { AppError, Errors } = require('../utils/errors');

/**
 * Global Error Handler sesuai format kontrak API:
 * { "error": { "code": "...", "message": "...", "fields": {...} } }
 */
function errorMiddleware(err, req, res, _next) {
  // 1. JSON body tidak valid (SyntaxError dari express.json)
  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    const badReq = Errors.badRequest();
    return res.status(badReq.status).json({
      error: { code: badReq.code, message: badReq.message },
    });
  }

  // 1b. Body JSON melebihi batas express.json
  if (err && err.type === 'entity.too.large') {
    const badReq = Errors.badRequest();
    return res.status(badReq.status).json({
      error: { code: badReq.code, message: badReq.message },
    });
  }

  // 2. Error ukuran berkas dari Multer
  if (err instanceof multer.MulterError) {
    if (err.code === 'LIMIT_FILE_SIZE') {
      const limitMb = req.uploadLimitMb || 2;
      const tooLarge = Errors.fileTooLarge(limitMb);
      return res.status(tooLarge.status).json({
        error: { code: tooLarge.code, message: tooLarge.message },
      });
    }
    const badReq = Errors.badRequest('Format unggahan berkas tidak valid.');
    return res.status(badReq.status).json({
      error: { code: badReq.code, message: badReq.message },
    });
  }

  // 3. Error aplikasi yang sudah terdefinisi (AppError)
  if (err instanceof AppError) {
    const payload = {
      code: err.code,
      message: err.message,
    };
    if (err.status === 422 && err.fields && Object.keys(err.fields).length > 0) {
      payload.fields = err.fields;
    }
    return res.status(err.status).json({ error: payload });
  }

  // 4. Error format UUID PostgreSQL (22P02 -> invalid_text_representation)
  if (err && err.code === '22P02') {
    const notFound = Errors.notFound();
    return res.status(notFound.status).json({
      error: { code: notFound.code, message: notFound.message },
    });
  }

  // 4b. Jaring pengaman: data ditolak constraint database (teks terlalu panjang,
  // CHECK gagal, NOT NULL, atau nilai unik bentrok karena dua permintaan bersamaan).
  // Validasi utama tetap di tiap route; ini mencegah kasus lolos menjadi 500.
  if (err && ['22001', '23502', '23505', '23514'].includes(err.code)) {
    const invalid = Errors.validation();
    return res.status(invalid.status).json({
      error: { code: invalid.code, message: invalid.message },
    });
  }

  // 5. Error tak terduga (500)
  console.error('[INTERNAL_ERROR]', err);
  const internal = Errors.internal();
  return res.status(internal.status).json({
    error: { code: internal.code, message: internal.message },
  });
}

module.exports = errorMiddleware;
