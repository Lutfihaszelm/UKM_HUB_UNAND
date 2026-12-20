export const API_BASE_URL = (
  import.meta.env.VITE_API_BASE_URL ||
  'https://ukmhubunand-production.up.railway.app/api/v1'
).replace(/\/+$/, '');

const TOKEN_KEY = 'ukmhub_admin_token';
const USER_KEY = 'ukmhub_admin_user';

export class ApiError extends Error {
  constructor(message, status = 0, code = '', fields = null) {
    super(message);
    this.status = status;
    this.code = code;
    this.fields = fields;
  }
}

let unauthorizedHandler = null;

export function setUnauthorizedHandler(handler) {
  unauthorizedHandler = handler;
}

export function getToken() {
  return localStorage.getItem(TOKEN_KEY);
}

export function saveSession(token, user) {
  localStorage.setItem(TOKEN_KEY, token);
  localStorage.setItem(USER_KEY, JSON.stringify(user));
}

export function loadUser() {
  if (!getToken()) return null;
  try {
    return JSON.parse(localStorage.getItem(USER_KEY) || 'null');
  } catch {
    return null;
  }
}

export function clearSession() {
  localStorage.removeItem(TOKEN_KEY);
  localStorage.removeItem(USER_KEY);
}

function buildUrl(path, query) {
  const url = new URL(API_BASE_URL + path);
  Object.entries(query || {}).forEach(([key, value]) => {
    if (value !== undefined && value !== null && value !== '') {
      url.searchParams.set(key, value);
    }
  });
  return url;
}

async function toApiError(response) {
  const json = await response.json().catch(() => null);
  const error = json && json.error;
  return new ApiError(
    (error && error.message) || `Permintaan gagal (HTTP ${response.status}).`,
    response.status,
    (error && error.code) || '',
    (error && error.fields) || null,
  );
}

async function request(method, path, { body, query, raw = false } = {}) {
  const token = getToken();
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;

  let payload;
  if (body instanceof FormData) {
    payload = body;
  } else if (body !== undefined) {
    headers['Content-Type'] = 'application/json';
    payload = JSON.stringify(body);
  }

  let response;
  try {
    response = await fetch(buildUrl(path, query), { method, headers, body: payload });
  } catch {
    throw new ApiError(
      'Tidak dapat terhubung ke server. Periksa koneksi internet atau alamat server.',
      0,
      'NETWORK',
    );
  }

  if (!response.ok) {
    const error = await toApiError(response);
    if (response.status === 401 && token && error.code !== 'INVALID_CREDENTIALS') {
      if (unauthorizedHandler) unauthorizedHandler(error.message);
    }
    throw error;
  }

  if (raw) return response;
  if (response.status === 204) return null;
  return response.json().catch(() => null);
}

export const api = {
  get: (path, query) => request('GET', path, { query }),
  post: (path, body) => request('POST', path, { body }),
  patch: (path, body) => request('PATCH', path, { body }),
  put: (path, body) => request('PUT', path, { body }),
  del: (path) => request('DELETE', path),
  blob: async (path) => (await request('GET', path, { raw: true })).blob(),
};

export function errorMessage(error) {
  if (error instanceof ApiError && error.fields) {
    const first = Object.values(error.fields)[0];
    if (first) return `${error.message} ${first}`;
  }
  return (error && error.message) || 'Terjadi kesalahan. Coba lagi.';
}
