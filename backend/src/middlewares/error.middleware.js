const multer = require('multer');
const { AppError, Errors } = require('../utils/errors');

function errorMiddleware(err, req, res, _next) {
  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    const badReq = Errors.badRequest();
    return res.status(badReq.status).json({
      error: { code: badReq.code, message: badReq.message },
    });
  }

  if (err && err.type === 'entity.too.large') {
    const badReq = Errors.badRequest();
    return res.status(badReq.status).json({
      error: { code: badReq.code, message: badReq.message },
    });
  }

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

  if (err && err.code === '22P02') {
    const notFound = Errors.notFound();
    return res.status(notFound.status).json({
      error: { code: notFound.code, message: notFound.message },
    });
  }

  if (err && ['22001', '23502', '23505', '23514'].includes(err.code)) {
    const invalid = Errors.validation();
    return res.status(invalid.status).json({
      error: { code: invalid.code, message: invalid.message },
    });
  }

  console.error('[INTERNAL_ERROR]', err);
  const internal = Errors.internal();
  return res.status(internal.status).json({
    error: { code: internal.code, message: internal.message },
  });
}

module.exports = errorMiddleware;
