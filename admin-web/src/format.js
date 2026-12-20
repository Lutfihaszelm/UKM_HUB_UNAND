export const CATEGORY_LABELS = {
  event: 'Event',
  lomba: 'Lomba',
  prestasi: 'Prestasi',
  pengumuman: 'Pengumuman',
  oprec: 'Open Recruitment',
};

export const STATUS_LABELS = {
  menunggu: 'Menunggu',
  seleksi: 'Seleksi Berkas',
  wawancara: 'Wawancara',
  diterima: 'Diterima',
  ditolak: 'Ditolak',
  dibatalkan: 'Dibatalkan',
};

export const NEXT_STATUSES = {
  menunggu: ['seleksi'],
  seleksi: ['wawancara', 'ditolak'],
  wawancara: ['diterima', 'ditolak'],
  diterima: [],
  ditolak: [],
  dibatalkan: [],
};

export const REPORT_REASON_LABELS = {
  spam: 'Spam',
  kasar: 'Kasar',
  tidak_relevan: 'Tidak relevan',
  lainnya: 'Lainnya',
};

export const ACCEPT_LABELS = {
  image: 'Gambar (JPG/PNG)',
  pdf: 'PDF',
  any: 'PDF atau gambar',
};

const dateTimeFormat = new Intl.DateTimeFormat('id-ID', {
  dateStyle: 'medium',
  timeStyle: 'short',
  timeZone: 'Asia/Jakarta',
});

export function formatDateTime(iso) {
  if (!iso) return '-';
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return '-';
  return `${dateTimeFormat.format(date)} WIB`;
}

export function toLocalInput(iso) {
  if (!iso) return '';
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return '';
  const pad = (value) => String(value).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(
    date.getHours(),
  )}:${pad(date.getMinutes())}`;
}

export function fromLocalInput(value) {
  if (!value) return '';
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? '' : date.toISOString();
}

export function formatSize(bytes) {
  if (!bytes && bytes !== 0) return '';
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${Math.round(bytes / 1024)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export function whatsappLink(number) {
  const digits = String(number || '').replace(/\D/g, '');
  if (!digits) return '';
  const international = digits.startsWith('0') ? `62${digits.slice(1)}` : digits;
  return `https://wa.me/${international}`;
}

export function oprecPhase(oprec) {
  if (!oprec) return { label: '-', tone: 'muted' };
  const now = Date.now();
  if (oprec.open_at && new Date(oprec.open_at).getTime() > now) {
    return { label: 'Belum dibuka', tone: 'info' };
  }
  if (oprec.is_closed || (oprec.close_at && new Date(oprec.close_at).getTime() < now)) {
    return { label: 'Ditutup', tone: 'muted' };
  }
  return { label: 'Dibuka', tone: 'success' };
}

export function linesToList(text) {
  return String(text || '')
    .split('\n')
    .map((line) => line.trim())
    .filter(Boolean);
}
