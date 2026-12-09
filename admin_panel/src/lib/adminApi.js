import { API_BASE_URL } from './supabase'

export class AdminApiError extends Error {
  constructor(message, status, code = '') {
    super(message)
    this.status = status
    this.code = code
  }
}

async function request(path, accessToken, options = {}) {
  const res = await fetch(`${API_BASE_URL}${path}`, {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${accessToken}`,
      ...(options.headers || {}),
    },
  })

  const text = await res.text()
  let data = null
  try {
    data = text ? JSON.parse(text) : null
  } catch {
    data = null
  }

  if (!res.ok) {
    const detail = data?.detail
    const message =
      (typeof detail === 'object' ? detail?.message : detail) ||
      data?.message ||
      `Request failed (${res.status})`
    const code = typeof detail === 'object' ? detail?.code || '' : ''
    throw new AdminApiError(message, res.status, code)
  }

  return data
}

export const adminApi = {
  getMe: (token) => request('/api/admin/me', token),
  getOverview: (token) => request('/api/admin/overview', token),
  getAnalytics: (token, state = 'Maharashtra', crop = 'Cotton') =>
    request(
      `/api/admin/analytics?state=${encodeURIComponent(state)}&crop=${encodeURIComponent(crop)}`,
      token
    ),
  getExpertRequests: (token) => request('/api/admin/expert-requests', token),
  updateExpertRequest: (token, id, payload) =>
    request(`/api/admin/expert-requests/${id}`, token, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  getFarmers: (token, search = '') => {
    const q = search.trim()
    return request(
      q ? `/api/admin/farmers?search=${encodeURIComponent(q)}` : '/api/admin/farmers',
      token
    )
  },
  updateUserRole: (token, userId, role) =>
    request(`/api/admin/users/${userId}/role`, token, {
      method: 'PATCH',
      body: JSON.stringify({ role }),
    }),
  updateUserBan: (token, userId, isBanned, reason = '') =>
    request(`/api/admin/users/${userId}/ban`, token, {
      method: 'PATCH',
      body: JSON.stringify({ is_banned: isBanned, reason }),
    }),
  getDatasets: (token) => request('/api/admin/datasets', token),
  getDatasetLogs: (token) => request('/api/admin/datasets/logs', token),
  getProducts: (token) => request('/api/products', token),
  getAuditLogs: (token) => request('/api/admin/audit-logs', token),
}
