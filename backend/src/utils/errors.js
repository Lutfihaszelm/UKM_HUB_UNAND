/**
 * Representasi error terstandar sesuai docs/api-contract.md.
 * Format JSON:
 * { "error": { "code": "...", "message": "...", "fields": {...} } }
 */
class AppError extends Error {
  constructor(status, code, message, fields = undefined) {
    super(message);
    this.name = 'AppError';
    this.status = status;
    this.code = code;
    this.fields = fields;
  }
}

/**
 * Seluruh 17 kode error resmi Bahasa Indonesia sesuai kontrak API.
 */
const Errors = {
  badRequest: (message = 'Permintaan tidak dapat dibaca.') =>
    new AppError(400, 'BAD_REQUEST', message),

  unauthenticated: (message = 'Sesi berakhir, silakan login lagi.') =>
    new AppError(401, 'UNAUTHENTICATED', message),

  invalidCredentials: (message = 'Email/NIM atau kata sandi salah.') =>
    new AppError(401, 'INVALID_CREDENTIALS', message),

  forbidden: (message = 'Kamu tidak punya akses ke data ini.') =>
    new AppError(403, 'FORBIDDEN', message),

  notFound: (message = 'Data tidak ditemukan.') =>
    new AppError(404, 'NOT_FOUND', message),

  emailTaken: (message = 'Email sudah terdaftar.') =>
    new AppError(409, 'EMAIL_TAKEN', message),

  nimTaken: (message = 'NIM sudah terdaftar.') =>
    new AppError(409, 'NIM_TAKEN', message),

  alreadyRegistered: (
    message = 'Kamu sudah mendaftar di open recruitment ini.'
  ) => new AppError(409, 'ALREADY_REGISTERED', message),

  oprecClosed: (message = 'Pendaftaran sudah ditutup.') =>
    new AppError(409, 'OPREC_CLOSED', message),

  registrationLocked: (
    message = 'Pendaftaran tidak bisa diubah karena sudah diproses.'
  ) => new AppError(409, 'REGISTRATION_LOCKED', message),

  invalidTransition: (message = 'Perubahan status tidak valid.') =>
    new AppError(409, 'INVALID_TRANSITION', message),

  slotHasFiles: (
    message = 'Slot berkas tidak bisa diubah karena sudah ada pendaftar yang mengunggah.'
  ) => new AppError(409, 'SLOT_HAS_FILES', message),

  hasRegistrations: (
    message = 'Postingan tidak bisa dihapus karena sudah ada pendaftar.'
  ) => new AppError(409, 'HAS_REGISTRATIONS', message),

  fileTooLarge: (limitMb = 2) =>
    new AppError(413, 'FILE_TOO_LARGE', `Ukuran berkas maksimal ${limitMb} MB.`),

  unsupportedFileType: (
    message = 'Jenis berkas tidak sesuai dengan yang diminta.'
  ) => new AppError(415, 'UNSUPPORTED_FILE_TYPE', message),

  validation: (fields = {}, message = 'Data belum valid.') =>
    new AppError(422, 'VALIDATION_ERROR', message, fields),

  internal: (message = 'Terjadi kesalahan di server. Coba lagi nanti.') =>
    new AppError(500, 'INTERNAL_ERROR', message),
};

module.exports = {
  AppError,
  Errors,
};
