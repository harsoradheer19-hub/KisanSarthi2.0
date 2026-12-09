import { useEffect, useState } from 'react'
import {
  Ban,
  BarChart3,
  Calendar,
  CheckCircle2,
  ChevronDown,
  ChevronUp,
  Clock,
  CloudRain,
  FileText,
  Globe,
  Image as ImageIcon,
  LayoutDashboard,
  Loader2,
  LogOut,
  MapPin,
  MessageSquare,
  Package,
  Phone,
  RefreshCw,
  Search,
  ShieldCheck,
  Sprout,
  UserCheck,
  Users,
  X,
  XCircle,
} from 'lucide-react'
import { KisanSarthiLogo } from '../components/KisanSarthiLogo'
import { adminApi } from '../lib/adminApi'

const ROLE_LABELS = {
  super_admin: 'Super Admin',
  admin: 'Admin',
  expert: 'Agricultural Expert',
  farmer: 'Farmer',
}

const AUTHORITY_RANK = {
  super_admin: 1,
  admin: 2,
  expert: 3,
}

export function AdminDashboardPage({ session, adminUser, onLogout }) {
  const token = session.access_token
  const isAdmin = adminUser.is_admin
  const isSuperAdmin = adminUser.is_super_admin
  const [activeTab, setActiveTab] = useState('overview')

  const [overview, setOverview] = useState(null)
  const [analytics, setAnalytics] = useState(null)
  const [analyticsState, setAnalyticsState] = useState('Maharashtra')
  const [analyticsCrop, setAnalyticsCrop] = useState('Cotton')
  const [analyticsLoading, setAnalyticsLoading] = useState(false)
  const [requests, setRequests] = useState([])
  const [expertsList, setExpertsList] = useState([])
  const [requestFilter, setRequestFilter] = useState('all')
  const [requestSearch, setRequestSearch] = useState('')
  const [expandedRequestIds, setExpandedRequestIds] = useState({})
  const [selectedAssignments, setSelectedAssignments] = useState({})
  const [previewImageUrl, setPreviewImageUrl] = useState(null)
  const [requestFeedback, setRequestFeedback] = useState('')
  const [farmers, setFarmers] = useState([])
  const [farmerSearch, setFarmerSearch] = useState('')
  const [authoritySearch, setAuthoritySearch] = useState('')
  const [roleEditingId, setRoleEditingId] = useState(null)
  const [banTarget, setBanTarget] = useState(null)
  const [banReason, setBanReason] = useState('')
  const [banBusyId, setBanBusyId] = useState(null)
  const [roleFeedback, setRoleFeedback] = useState('')
  const [products, setProducts] = useState([])
  const [auditLogs, setAuditLogs] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  const [updatingId, setUpdatingId] = useState(null)
  const [responseNotes, setResponseNotes] = useState({})

  const navItems = [
    { id: 'overview', label: 'Overview', icon: LayoutDashboard, visible: true },
    { id: 'analytics', label: 'Analytics', icon: BarChart3, visible: true },
    { id: 'requests', label: 'Expert Requests', icon: MessageSquare, visible: true },
    { id: 'farmers', label: 'Farmers', icon: Users, visible: isAdmin },
    { id: 'admins', label: 'Admins & Experts', icon: ShieldCheck, visible: isAdmin },
    { id: 'products', label: 'Agri Products', icon: Package, visible: true },
    { id: 'audit', label: 'Audit Logs', icon: FileText, visible: isAdmin },
  ].filter((item) => item.visible)

  const loadAnalytics = async (st = analyticsState, cr = analyticsCrop) => {
    setAnalyticsLoading(true)
    try {
      const data = await adminApi.getAnalytics(token, st, cr)
      setAnalytics(data)
    } catch (err) {
      setError(err?.message || 'Unable to load analytics.')
    } finally {
      setAnalyticsLoading(false)
    }
  }

  const loadData = async () => {
    setLoading(true)
    setError('')
    try {
      const [ov, reqRes, prodRes, anRes] = await Promise.all([
        adminApi.getOverview(token),
        adminApi.getExpertRequests(token),
        adminApi.getProducts(token),
        adminApi.getAnalytics(token, analyticsState, analyticsCrop),
      ])
      setOverview(ov)
      setRequests(reqRes?.requests || [])
      setExpertsList(reqRes?.experts || [])
      setProducts(Array.isArray(prodRes) ? prodRes : [])
      setAnalytics(anRes)

      if (isAdmin) {
        const [fRes, aRes] = await Promise.all([
          adminApi.getFarmers(token),
          adminApi.getAuditLogs(token),
        ])
        setFarmers(fRes?.users || [])
        setAuditLogs(aRes?.logs || [])
      }
    } catch (err) {
      setError(err?.message || 'Unable to load dashboard data.')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    loadData()
  }, [token])

  const handleRequestUpdate = async (reqId, nextStatus, overrideExpertId) => {
    setUpdatingId(reqId)
    setError('')
    setRequestFeedback('')
    try {
      const payload = {
        status: nextStatus,
        expert_response: responseNotes[reqId] ?? undefined,
      }
      const chosenExpert =
        overrideExpertId !== undefined ? overrideExpertId : selectedAssignments[reqId]
      if (isAdmin && chosenExpert) {
        payload.assigned_expert_id = chosenExpert
      }
      await adminApi.updateExpertRequest(token, reqId, payload)
      await loadData()
      setRequestFeedback(`Request #${reqId} updated to ${nextStatus.replace('_', ' ')}.`)
    } catch (err) {
      setError(err?.message || 'Failed to update expert request.')
    } finally {
      setUpdatingId(null)
    }
  }

  const toggleExpandRequest = (reqId) => {
    setExpandedRequestIds((prev) => ({ ...prev, [reqId]: !prev[reqId] }))
  }

  const handleRoleChange = async (targetUserId, newRole) => {
    setRoleEditingId(targetUserId)
    setRoleFeedback('')
    setError('')
    try {
      const updated = await adminApi.updateUserRole(token, targetUserId, newRole)
      setFarmers((prev) =>
        prev.map((u) => (u.id === targetUserId ? { ...u, role: updated.role } : u))
      )
      setRoleFeedback(`Updated role to "${updated.role}".`)
      if (isAdmin) {
        const aRes = await adminApi.getAuditLogs(token)
        setAuditLogs(aRes?.logs || [])
      }
    } catch (err) {
      setError(err?.message || 'Failed to update user role.')
    } finally {
      setRoleEditingId(null)
    }
  }

  const handleBanSubmit = async (targetUser, shouldBan, reasonText = '') => {
    setBanBusyId(targetUser.id)
    setRoleFeedback('')
    setError('')
    try {
      const updated = await adminApi.updateUserBan(token, targetUser.id, shouldBan, reasonText)
      setFarmers((prev) =>
        prev.map((u) =>
          u.id === targetUser.id
            ? {
                ...u,
                is_banned: updated.is_banned,
                banned_at: updated.banned_at,
                banned_reason: updated.banned_reason,
              }
            : u
        )
      )
      setBanTarget(null)
      setBanReason('')
      setRoleFeedback(
        shouldBan
          ? `Permanently banned ${targetUser.full_name || targetUser.email}. Only a Super Admin can uplift this ban.`
          : `Ban uplifted for ${targetUser.full_name || targetUser.email}. They can now sign in again.`
      )
      if (isAdmin) {
        const aRes = await adminApi.getAuditLogs(token)
        setAuditLogs(aRes?.logs || [])
      }
    } catch (err) {
      setError(err?.message || 'Failed to update ban status.')
    } finally {
      setBanBusyId(null)
    }
  }

  const filterByQuery = (list, query) => {
    const q = query.trim().toLowerCase()
    if (!q) return list
    return list.filter(
      (u) =>
        (u.full_name || '').toLowerCase().includes(q) ||
        (u.email || '').toLowerCase().includes(q) ||
        (u.phone || '').toLowerCase().includes(q)
    )
  }

  const onlyFarmers = farmers.filter((u) => (u.role || 'farmer') === 'farmer')
  const authorityUsers = farmers
    .filter((u) => (u.role || 'farmer') !== 'farmer')
    .sort((a, b) => (AUTHORITY_RANK[a.role] || 99) - (AUTHORITY_RANK[b.role] || 99))

  const filteredFarmers = filterByQuery(onlyFarmers, farmerSearch)
  const filteredAuthorities = filterByQuery(authorityUsers, authoritySearch)

  return (
    <div className="min-h-screen flex bg-[#F8FBF8] text-[#172B24]">
      {/* Sidebar */}
      <aside className="w-64 shrink-0 bg-white border-r border-[#DDE7DF] flex flex-col justify-between">
        <div>
          <div className="px-5 py-5 border-b border-[#E5EDE7]">
            <KisanSarthiLogo size={36} />
          </div>

          <nav className="p-3 space-y-1">
            {navItems.map((item) => {
              const Icon = item.icon
              const active = activeTab === item.id
              const handleRoleChange = async (targetUserId, newRole) => {
    setRoleEditingId(targetUserId)
    setRoleFeedback('')
    setError('')
    try {
      const updated = await adminApi.updateUserRole(token, targetUserId, newRole)
      setFarmers((prev) =>
        prev.map((u) => (u.id === targetUserId ? { ...u, role: updated.role } : u))
      )
      setRoleFeedback(`Updated role to "${updated.role}".`)
      if (isAdmin) {
        const aRes = await adminApi.getAuditLogs(token)
        setAuditLogs(aRes?.logs || [])
      }
    } catch (err) {
      setError(err?.message || 'Failed to update user role.')
    } finally {
      setRoleEditingId(null)
    }
  }

  const handleBanSubmit = async (targetUser, shouldBan, reasonText = '') => {
    setBanBusyId(targetUser.id)
    setRoleFeedback('')
    setError('')
    try {
      const updated = await adminApi.updateUserBan(token, targetUser.id, shouldBan, reasonText)
      setFarmers((prev) =>
        prev.map((u) =>
          u.id === targetUser.id
            ? {
                ...u,
                is_banned: updated.is_banned,
                banned_at: updated.banned_at,
                banned_reason: updated.banned_reason,
              }
            : u
        )
      )
      setBanTarget(null)
      setBanReason('')
      setRoleFeedback(
        shouldBan
          ? `Permanently banned ${targetUser.full_name || targetUser.email}. Only a Super Admin can uplift this ban.`
          : `Ban uplifted for ${targetUser.full_name || targetUser.email}. They can now sign in again.`
      )
      if (isAdmin) {
        const aRes = await adminApi.getAuditLogs(token)
        setAuditLogs(aRes?.logs || [])
      }
    } catch (err) {
      setError(err?.message || 'Failed to update ban status.')
    } finally {
      setBanBusyId(null)
    }
  }

  const filterByQuery = (list, query) => {
    const q = query.trim().toLowerCase()
    if (!q) return list
    return list.filter(
      (u) =>
        (u.full_name || '').toLowerCase().includes(q) ||
        (u.email || '').toLowerCase().includes(q) ||
        (u.phone || '').toLowerCase().includes(q)
    )
  }

  const onlyFarmers = farmers.filter((u) => (u.role || 'farmer') === 'farmer')
  const authorityUsers = farmers
    .filter((u) => (u.role || 'farmer') !== 'farmer')
    .sort((a, b) => (AUTHORITY_RANK[a.role] || 99) - (AUTHORITY_RANK[b.role] || 99))

  const filteredFarmers = filterByQuery(onlyFarmers, farmerSearch)
  const filteredAuthorities = filterByQuery(authorityUsers, authoritySearch)

  return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => setActiveTab(item.id)}
                  className={`w-full flex items-center gap-3 rounded-xl px-3.5 py-2.5 text-sm font-medium transition-colors cursor-pointer ${
                    active
                      ? 'bg-[#198754] text-white'
                      : 'text-[#172B24] hover:bg-[#EAF5EC] hover:text-[#14532D]'
                  }`}
                >
                  <Icon className="h-4 w-4 shrink-0" />
                  <span>{item.label}</span>
                </button>
              )
            })}
          </nav>
        </div>

        <div className="p-4 border-t border-[#E5EDE7] space-y-3">
          <div className="rounded-xl bg-[#EAF5EC] px-3.5 py-2.5">
            <div className="flex items-center gap-1.5 text-xs font-semibold text-[#14532D]">
              <ShieldCheck className="h-3.5 w-3.5" />
              <span>{ROLE_LABELS[adminUser.role] || adminUser.role}</span>
            </div>
            <div className="mt-1 text-xs text-[#172B24] font-medium truncate">
              {adminUser.full_name}
            </div>
            <div className="text-[11px] text-[#64748B] truncate">{adminUser.email}</div>
          </div>

          <button
            type="button"
            onClick={onLogout}
            className="w-full inline-flex items-center justify-center gap-2 rounded-xl border border-[#DDE7DF] bg-white hover:bg-[#FEF2F2] hover:border-[#DC2626]/30 hover:text-[#B91C1C] px-3.5 py-2 text-sm font-medium transition-colors cursor-pointer"
          >
            <LogOut className="h-4 w-4" />
            <span>Sign Out</span>
          </button>
        </div>
      </aside>

      {/* Main Content */}
      <div className="flex-1 flex flex-col min-w-0">
        <header className="bg-white border-b border-[#DDE7DF] px-8 py-4 flex items-center justify-between">
          <div>
            <h1 className="text-xl font-bold text-[#172B24]">
              {navItems.find((n) => n.id === activeTab)?.label || 'Admin Dashboard'}
            </h1>
            <p className="text-xs text-[#64748B]">
              Kisan Sarthi Operations &amp; Agricultural Management Portal
            </p>
          </div>
          <button
            type="button"
            onClick={loadData}
            disabled={loading}
            className="inline-flex items-center gap-2 rounded-xl border border-[#DDE7DF] bg-white hover:bg-[#EAF5EC] px-3.5 py-2 text-xs font-semibold text-[#14532D] transition-colors cursor-pointer"
          >
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? 'animate-spin' : ''}`} />
            <span>Refresh</span>
          </button>
        </header>

        <main className="flex-1 p-8 overflow-y-auto">
          {error && (
            <div className="mb-6 rounded-xl border border-[#DC2626]/25 bg-[#FEF2F2] px-4 py-3 text-sm text-[#B91C1C]">
              {error}
            </div>
          )}

          {loading && !overview ? (
            <div className="flex items-center justify-center py-24 text-[#198754]">
              <Loader2 className="h-7 w-7 animate-spin" />
            </div>
          ) : (
            <>
              {activeTab === 'overview' && overview && (
                <div className="space-y-6">
                  <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
                    {isAdmin && (
                      <StatCard
                        label="Registered Farmers"
                        value={overview.farmers_count ?? 0}
                        icon={Users}
                      />
                    )}
                    {isAdmin && (
                      <StatCard
                        label="Registered Farmer Crops"
                        value={overview.farmer_crops_count ?? 0}
                        icon={Sprout}
                      />
                    )}
                    <StatCard
                      label="Pending Expert Requests"
                      value={overview.expert_requests_pending ?? 0}
                      sub={`Total: ${overview.expert_requests_total ?? 0}`}
                      icon={MessageSquare}
                    />
                    <StatCard
                      label="Active Agri Products"
                      value={overview.products_count ?? 0}
                      icon={Package}
                    />
                  </div>

                  <div className="bg-white border border-[#DDE7DF] rounded-2xl p-6">
                    <h2 className="text-base font-bold text-[#172B24] mb-4">
                      Recent Expert Assistance Requests
                    </h2>
                    {requests.length === 0 ? (
                      <p className="text-sm text-[#64748B]">
                        No expert requests submitted yet.
                      </p>
                    ) : (
                      <div className="divide-y divide-[#E5EDE7]">
                        {requests.slice(0, 5).map((r) => (
                          <div key={r.id} className="py-3 flex items-center justify-between gap-4">
                            <div>
                              <div className="text-sm font-semibold text-[#172B24]">
                                {r.request_code} — {r.crop_name || 'Crop'} ({r.problem_category || 'General'})
                              </div>
                              <div className="text-xs text-[#64748B]">
                                {r.full_name || 'Farmer'} • {r.district || r.state || 'India'}
                              </div>
                            </div>
                            <span className="rounded-full bg-[#EAF5EC] px-3 py-1 text-xs font-semibold text-[#14532D] uppercase">
                              {r.status}
                            </span>
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                </div>
              )}

              {activeTab === 'analytics' && (
                <AnalyticsView
                  analytics={analytics}
                  loading={analyticsLoading}
                  selectedState={analyticsState}
                  selectedCrop={analyticsCrop}
                  onFilterChange={(nextState, nextCrop) => {
                    setAnalyticsState(nextState)
                    setAnalyticsCrop(nextCrop)
                    loadAnalytics(nextState, nextCrop)
                  }}
                />
              )}

              {activeTab === 'requests' && (
                <ExpertRequestsView
                  requests={requests}
                  expertsList={expertsList}
                  isAdmin={isAdmin}
                  requestFilter={requestFilter}
                  onFilterChange={setRequestFilter}
                  requestSearch={requestSearch}
                  onSearchChange={setRequestSearch}
                  expandedRequestIds={expandedRequestIds}
                  onToggleExpand={toggleExpandRequest}
                  selectedAssignments={selectedAssignments}
                  onAssignmentChange={(id, expertId) =>
                    setSelectedAssignments((prev) => ({ ...prev, [id]: expertId }))
                  }
                  responseNotes={responseNotes}
                  onResponseChange={(id, text) =>
                    setResponseNotes((prev) => ({ ...prev, [id]: text }))
                  }
                  updatingId={updatingId}
                  requestFeedback={requestFeedback}
                  onUpdateStatus={handleRequestUpdate}
                  onPreviewImage={setPreviewImageUrl}
                />
              )}

              {activeTab === 'farmers' && isAdmin && (
                <UserDirectoryTable
                  title="Registered Farmers"
                  subtitle="Farmer accounts registered on Kisan Sarthi."
                  users={filteredFarmers}
                  totalCount={onlyFarmers.length}
                  search={farmerSearch}
                  onSearchChange={setFarmerSearch}
                  searchPlaceholder="Search farmer by Name, Email, or Phone..."
                  emptyText="No farmers found."
                  isSuperAdmin={isSuperAdmin}
                  allowRoleEdit={false}
                  currentAdminId={adminUser.id}
                  roleEditingId={roleEditingId}
                  banBusyId={banBusyId}
                  roleFeedback={roleFeedback}
                  onRoleChange={handleRoleChange}
                  onRequestBan={(u) => {
                    setBanReason('')
                    setBanTarget(u)
                  }}
                  onUpliftBan={(u) => handleBanSubmit(u, false)}
                />
              )}

              {activeTab === 'admins' && isAdmin && (
                <UserDirectoryTable
                  title="Administration & Expert Authority"
                  subtitle="Ordered in descending order of authority: Super Admin → Admin → Agricultural Expert."
                  users={filteredAuthorities}
                  totalCount={authorityUsers.length}
                  search={authoritySearch}
                  onSearchChange={setAuthoritySearch}
                  searchPlaceholder="Search admin or expert by Name, Email, or Phone..."
                  emptyText="No administrators or experts found."
                  isSuperAdmin={isSuperAdmin}
                  allowRoleEdit={isSuperAdmin}
                  currentAdminId={adminUser.id}
                  roleEditingId={roleEditingId}
                  banBusyId={banBusyId}
                  roleFeedback={roleFeedback}
                  onRoleChange={handleRoleChange}
                  onRequestBan={(u) => {
                    setBanReason('')
                    setBanTarget(u)
                  }}
                  onUpliftBan={(u) => handleBanSubmit(u, false)}
                  showAuthorityOrder
                />
              )}

              {activeTab === 'products' && (
                <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
                  {products.map((p) => (
                    <div
                      key={p.id}
                      className="bg-white border border-[#DDE7DF] rounded-2xl p-5 space-y-2"
                    >
                      <div className="flex items-center justify-between">
                        <span className="rounded-md bg-[#EAF5EC] px-2.5 py-0.5 text-xs font-semibold text-[#14532D]">
                          {p.category}
                        </span>
                        <span className="text-base font-bold text-[#14532D]">₹{p.price_inr}</span>
                      </div>
                      <div className="text-sm font-bold">{p.name}</div>
                      <div className="text-xs text-[#64748B]">
                        {p.brand} • {p.pack_size} • Seller: {p.seller_name}
                      </div>
                    </div>
                  ))}
                </div>
              )}

              {activeTab === 'audit' && isAdmin && (
                <div className="bg-white border border-[#DDE7DF] rounded-2xl p-6">
                  {auditLogs.length === 0 ? (
                    <p className="text-sm text-[#64748B]">No audit log entries recorded yet.</p>
                  ) : (
                    <div className="divide-y divide-[#E5EDE7]">
                      {auditLogs.map((a) => (
                        <div key={a.id} className="py-3 text-sm">
                          <span className="font-semibold">{a.action}</span> on{' '}
                          <span className="text-[#14532D]">{a.table_name}</span> ({a.record_id})
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              )}
            </>
          )}
        </main>
      </div>

      {/* Crop Photo Lightbox */}
      {previewImageUrl && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 p-6"
          onClick={() => setPreviewImageUrl(null)}
        >
          <div
            className="relative max-w-3xl w-full bg-white rounded-2xl p-3 shadow-xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between px-2 pb-2">
              <span className="text-sm font-bold text-[#172B24]">Uploaded Crop Photo</span>
              <button
                type="button"
                onClick={() => setPreviewImageUrl(null)}
                className="rounded-lg p-1 text-[#64748B] hover:bg-[#F8FBF8] hover:text-[#172B24] cursor-pointer"
              >
                <X className="h-5 w-5" />
              </button>
            </div>
            <img
              src={previewImageUrl}
              alt="Farmer uploaded crop"
              className="max-h-[75vh] w-full object-contain rounded-xl bg-[#F8FBF8]"
            />
          </div>
        </div>
      )}

      {/* Super Admin Ban Confirmation Modal */}
      {banTarget && isSuperAdmin && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 px-4">
          <div className="w-full max-w-md rounded-2xl bg-white border border-[#DDE7DF] shadow-lg p-6 space-y-4">
            <div className="flex items-start gap-3">
              <div className="h-10 w-10 rounded-full bg-[#FEF2F2] flex items-center justify-center text-[#B91C1C] shrink-0">
                <Ban className="h-5 w-5" />
              </div>
              <div>
                <h3 className="text-base font-bold text-[#172B24]">
                  Permanently Ban Account
                </h3>
                <p className="mt-1 text-xs text-[#64748B] leading-relaxed">
                  Banning <span className="font-semibold text-[#172B24]">{banTarget.full_name || banTarget.email}</span>{' '}
                  prevents them from ever signing in again until a Super Admin uplifts the ban.
                </p>
              </div>
            </div>

            <div>
              <label className="block text-xs font-semibold text-[#172B24] mb-1.5">
                Reason (Optional)
              </label>
              <input
                type="text"
                value={banReason}
                onChange={(e) => setBanReason(e.target.value)}
                placeholder="e.g. Policy violation or unauthorised access"
                className="w-full rounded-xl border border-[#DDE7DF] px-3.5 py-2 text-sm focus:outline-none focus:border-[#B91C1C]"
              />
            </div>

            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                disabled={banBusyId === banTarget.id}
                onClick={() => setBanTarget(null)}
                className="rounded-xl border border-[#DDE7DF] bg-white hover:bg-[#F8FBF8] px-4 py-2 text-xs font-semibold text-[#172B24] cursor-pointer"
              >
                Cancel
              </button>
              <button
                type="button"
                disabled={banBusyId === banTarget.id}
                onClick={() => handleBanSubmit(banTarget, true, banReason)}
                className="inline-flex items-center gap-1.5 rounded-xl bg-[#B91C1C] hover:bg-[#991B1B] px-4 py-2 text-xs font-semibold text-white cursor-pointer"
              >
                {banBusyId === banTarget.id ? (
                  <>
                    <Loader2 className="h-3.5 w-3.5 animate-spin" />
                    <span>Banning...</span>
                  </>
                ) : (
                  <>
                    <Ban className="h-3.5 w-3.5" />
                    <span>Confirm Permanent Ban</span>
                  </>
                )}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}

function UserDirectoryTable({
  title,
  subtitle,
  users,
  totalCount,
  search,
  onSearchChange,
  searchPlaceholder,
  emptyText,
  isSuperAdmin,
  allowRoleEdit = false,
  currentAdminId,
  roleEditingId,
  banBusyId,
  roleFeedback,
  onRoleChange,
  onRequestBan,
  onUpliftBan,
  showAuthorityOrder = false,
}) {
  return (
    <div className="space-y-4">
      <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-3">
        <div>
          <h2 className="text-base font-bold text-[#172B24]">{title}</h2>
          <p className="text-xs text-[#64748B]">{subtitle}</p>
        </div>
        <div className="text-xs text-[#64748B]">
          Showing <span className="font-semibold text-[#172B24]">{users.length}</span> of{' '}
          <span className="font-semibold text-[#172B24]">{totalCount}</span> accounts
        </div>
      </div>

      <div className="relative max-w-md">
        <Search className="h-4 w-4 text-[#64748B] absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
        <input
          type="text"
          value={search}
          onChange={(e) => onSearchChange(e.target.value)}
          placeholder={searchPlaceholder}
          className="w-full rounded-xl border border-[#DDE7DF] bg-white pl-10 pr-9 py-2.5 text-sm text-[#172B24] placeholder:text-[#94A3B8] focus:outline-none focus:border-[#198754] focus:ring-2 focus:ring-[#EAF5EC]"
        />
        {search && (
          <button
            type="button"
            onClick={() => onSearchChange('')}
            aria-label="Clear search"
            className="absolute right-3 top-1/2 -translate-y-1/2 text-[#64748B] hover:text-[#172B24] cursor-pointer"
          >
            <X className="h-4 w-4" />
          </button>
        )}
      </div>

      {roleFeedback && (
        <div className="rounded-xl border border-[#198754]/30 bg-[#EAF5EC] px-4 py-2.5 text-sm text-[#14532D] font-medium">
          {roleFeedback}
        </div>
      )}

      <div className="bg-white border border-[#DDE7DF] rounded-2xl overflow-hidden">
        <table className="w-full text-left text-sm">
          <thead className="bg-[#F8FBF8] border-b border-[#DDE7DF] text-xs uppercase text-[#64748B]">
            <tr>
              {showAuthorityOrder && <th className="px-5 py-3">Rank</th>}
              <th className="px-5 py-3">Name</th>
              <th className="px-5 py-3">Email / Phone</th>
              <th className="px-5 py-3">Location</th>
              <th className="px-5 py-3">Role / Status</th>
              {allowRoleEdit && <th className="px-5 py-3">Edit Role</th>}
              {isSuperAdmin && <th className="px-5 py-3">Ban Access</th>}
            </tr>
          </thead>
          <tbody className="divide-y divide-[#E5EDE7]">
            {users.length === 0 ? (
              <tr>
                <td
                  colSpan={(showAuthorityOrder ? 1 : 0) + 4 + (allowRoleEdit ? 1 : 0) + (isSuperAdmin ? 1 : 0)}
                  className="px-5 py-8 text-center text-sm text-[#64748B]"
                >
                  {search ? `No records match "${search}".` : emptyText}
                </td>
              </tr>
            ) : (
              users.map((u) => {
                const isSelf = u.id === currentAdminId
                const rank = AUTHORITY_RANK[u.role]
                const isTop = u.role === 'super_admin'
                const isBanned = u.is_banned === true
                return (
                  <tr key={u.id} className={isBanned ? 'bg-[#FEF2F2]/45' : ''}>
                    {showAuthorityOrder && (
                      <td className="px-5 py-3 text-xs font-bold text-[#14532D]">
                        #{rank || '—'}
                      </td>
                    )}
                    <td className="px-5 py-3 font-medium">
                      {u.full_name || '—'}
                      {isSelf && (
                        <span className="ml-2 text-[11px] font-semibold text-[#198754]">
                          (You)
                        </span>
                      )}
                    </td>
                    <td className="px-5 py-3 text-xs text-[#64748B]">
                      {u.email || '—'}
                      {u.phone ? ` • ${u.phone}` : ''}
                    </td>
                    <td className="px-5 py-3 text-xs text-[#64748B]">
                      {[u.farmer_profiles?.district, u.farmer_profiles?.state]
                        .filter(Boolean)
                        .join(', ') || '—'}
                    </td>
                    <td className="px-5 py-3">
                      <div className="flex flex-wrap items-center gap-1.5">
                        <span
                          className={`rounded-full px-2.5 py-0.5 text-xs font-semibold ${
                            isTop
                              ? 'bg-[#14532D] text-white'
                              : 'bg-[#EAF5EC] text-[#14532D]'
                          }`}
                        >
                          {ROLE_LABELS[u.role] || u.role}
                        </span>
                        {isBanned && (
                          <span
                            title={u.banned_reason || 'Permanently banned by Super Admin'}
                            className="rounded-full bg-[#FEF2F2] border border-[#DC2626]/30 px-2.5 py-0.5 text-xs font-semibold text-[#B91C1C]"
                          >
                            Banned
                          </span>
                        )}
                      </div>
                    </td>
                    {allowRoleEdit && (
                      <td className="px-5 py-3">
                        <div className="inline-flex items-center gap-2">
                          <select
                            value={u.role}
                            disabled={isSelf || roleEditingId === u.id}
                            onChange={(e) => onRoleChange(u.id, e.target.value)}
                            aria-label={`Change role for ${u.full_name || u.email}`}
                            className="rounded-lg border border-[#DDE7DF] bg-white px-2.5 py-1.5 text-xs font-medium text-[#172B24] focus:outline-none focus:border-[#198754] disabled:opacity-50 cursor-pointer"
                          >
                            <option value="expert">Expert</option>
                            <option value="admin">Admin</option>
                            <option value="super_admin">Super Admin</option>
                          </select>
                          {roleEditingId === u.id && (
                            <Loader2 className="h-3.5 w-3.5 animate-spin text-[#198754]" />
                          )}
                        </div>
                      </td>
                    )}
                    {isSuperAdmin && (
                      <td className="px-5 py-3">
                        {isSelf ? (
                          <span className="text-xs text-[#64748B]">—</span>
                        ) : isBanned ? (
                          <button
                            type="button"
                            disabled={banBusyId === u.id}
                            onClick={() => onUpliftBan(u)}
                            className="inline-flex items-center gap-1.5 rounded-lg border border-[#198754] bg-[#EAF5EC] hover:bg-[#198754] hover:text-white px-2.5 py-1.5 text-xs font-semibold text-[#14532D] transition-colors cursor-pointer"
                          >
                            {banBusyId === u.id ? (
                              <Loader2 className="h-3.5 w-3.5 animate-spin" />
                            ) : (
                              <CheckCircle2 className="h-3.5 w-3.5" />
                            )}
                            <span>Uplift Ban</span>
                          </button>
                        ) : (
                          <button
                            type="button"
                            disabled={banBusyId === u.id}
                            onClick={() => onRequestBan(u)}
                            className="inline-flex items-center gap-1.5 rounded-lg border border-[#DC2626]/40 bg-white hover:bg-[#FEF2F2] px-2.5 py-1.5 text-xs font-semibold text-[#B91C1C] transition-colors cursor-pointer"
                          >
                            <Ban className="h-3.5 w-3.5" />
                            <span>Ban</span>
                          </button>
                        )}
                      </td>
                    )}
                  </tr>
                )
              })
            )}
          </tbody>
        </table>
      </div>
    </div>
  )
}

function AnalyticsView({ analytics, loading, selectedState, selectedCrop, onFilterChange }) {
  const STATES = [
    'Maharashtra',
    'Madhya Pradesh',
    'Gujarat',
    'Punjab',
    'Uttar Pradesh',
    'Rajasthan',
    'Karnataka',
    'Telangana',
    'Andhra Pradesh',
    'Tamil Nadu',
  ]
  const CROPS = ['Cotton', 'Rice', 'Wheat', 'Sugarcane', 'Soybean', 'Maize', 'Groundnut', 'Onion']

  if (!analytics) {
    return (
      <div className="bg-white border border-[#DDE7DF] rounded-2xl p-8 text-center text-sm text-[#64748B]">
        Loading analytics...
      </div>
    )
  }

  const climate = analytics.climate_summary || {}
  const enso = analytics.enso_outlook || {}
  const imd = climate.imd_2025_grid || null
  const ndvi = climate.regional_ndvi || null
  const trend = analytics.production_trend || []
  const maxProd = Math.max(1, ...trend.map((t) => t.production || 0))

  return (
    <div className="space-y-6">
      {/* Filter Toolbar */}
      <div className="bg-white border border-[#DDE7DF] rounded-2xl p-5 flex flex-wrap items-center justify-between gap-4">
        <div>
          <h2 className="text-base font-bold text-[#172B24]">
            Agricultural &amp; Platform Analytics
          </h2>
          <p className="text-xs text-[#64748B]">
            Platform activity metrics alongside historical Indian state crop production &amp; IMD climate indicators.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <select
            value={selectedState}
            onChange={(e) => onFilterChange(e.target.value, selectedCrop)}
            aria-label="Filter analytics by state"
            className="rounded-xl border border-[#DDE7DF] bg-white px-3 py-2 text-xs font-semibold text-[#172B24] focus:outline-none focus:border-[#198754] cursor-pointer"
          >
            {STATES.map((s) => (
              <option key={s} value={s}>
                {s}
              </option>
            ))}
          </select>

          <select
            value={selectedCrop}
            onChange={(e) => onFilterChange(selectedState, e.target.value)}
            aria-label="Filter analytics by crop"
            className="rounded-xl border border-[#DDE7DF] bg-white px-3 py-2 text-xs font-semibold text-[#172B24] focus:outline-none focus:border-[#198754] cursor-pointer"
          >
            {CROPS.map((c) => (
              <option key={c} value={c}>
                {c}
              </option>
            ))}
          </select>

          {loading && <Loader2 className="h-4 w-4 animate-spin text-[#198754]" />}
        </div>
      </div>

      {/* Platform Breakdown Cards */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        <BreakdownCard
          title="Ask Sarthi Advisories by Crop"
          emptyText="No AI advisories generated yet."
          items={analytics.advisories_by_crop || []}
        />
        <BreakdownCard
          title="Top Reported Farming Problems"
          emptyText="No farming problem categories recorded yet."
          items={analytics.advisories_by_problem || []}
        />
        <BreakdownCard
          title="Expert Requests by Status"
          emptyText="No expert requests submitted yet."
          items={analytics.requests_by_status || []}
        />
        <BreakdownCard
          title="Farmer Registered Crops"
          emptyText="No farmer crops registered yet."
          items={analytics.farmer_crops_breakdown || []}
        />
      </div>

      {/* Historical Production Bar Chart */}
      <div className="bg-white border border-[#DDE7DF] rounded-2xl p-6 space-y-4">
        <div className="flex items-center justify-between gap-4">
          <div>
            <h3 className="text-base font-bold text-[#172B24]">
              Historical {selectedCrop} Production — {selectedState}
            </h3>
            <p className="text-xs text-[#64748B]">
              Multi-year state output summary from historical Indian crop production records (units as reported in source).
            </p>
          </div>
          <span className="rounded-full bg-[#EAF5EC] px-3 py-1 text-xs font-semibold text-[#14532D]">
            {trend.length} Years
          </span>
        </div>

        {trend.length === 0 ? (
          <p className="text-sm text-[#64748B] py-4">
            No historical records found for {selectedCrop} in {selectedState}.
          </p>
        ) : (
          <div className="space-y-2.5 pt-1">
            {trend.map((pt) => {
              const pct = Math.max(4, Math.round(((pt.production || 0) / maxProd) * 100))
              return (
                <div key={pt.year} className="flex items-center gap-3 text-xs">
                  <div className="w-12 font-semibold text-[#172B24]">{pt.year}</div>
                  <div className="flex-1 h-6 rounded-lg bg-[#F8FBF8] border border-[#E5EDE7] overflow-hidden">
                    <div
                      className="h-full bg-[#198754] rounded-lg"
                      style={{ width: `${pct}%` }}
                    />
                  </div>
                  <div className="w-28 text-right font-semibold text-[#14532D]">
                    {Math.round(pt.production).toLocaleString()}
                  </div>
                </div>
              )
            })}
          </div>
        )}
      </div>

      {/* Regional Climate & ENSO Cards */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        <div className="bg-white border border-[#DDE7DF] rounded-2xl p-6 space-y-3">
          <div className="flex items-center gap-2 text-[#14532D] font-bold text-base">
            <CloudRain className="h-5 w-5 text-[#198754]" />
            <span>Regional Climate Reference — {climate.state || selectedState}</span>
          </div>
          <div className="divide-y divide-[#E5EDE7] text-sm">
            <div className="py-2.5 flex justify-between">
              <span className="text-[#64748B]">Monthly Normal Rainfall (LPA)</span>
              <span className="font-semibold">
                {climate.current_month_lpa_mm != null ? `${climate.current_month_lpa_mm} mm` : '—'}
              </span>
            </div>
            <div className="py-2.5 flex justify-between">
              <span className="text-[#64748B]">IMD 2025 Grid Annual Rainfall</span>
              <span className="font-semibold">
                {imd ? `${imd.annual_total_mm} mm (${imd.rainy_days_count} rainy days)` : '—'}
              </span>
            </div>
            <div className="py-2.5 flex justify-between">
              <span className="text-[#64748B]">Regional Satellite NDVI</span>
              <span className="font-semibold">
                {ndvi ? `${ndvi.mean_ndvi} (${ndvi.region}, ${ndvi.composite_end})` : '—'}
              </span>
            </div>
          </div>
        </div>

        <div className="bg-white border border-[#DDE7DF] rounded-2xl p-6 space-y-3">
          <div className="flex items-center gap-2 text-[#14532D] font-bold text-base">
            <Globe className="h-5 w-5 text-[#198754]" />
            <span>Seasonal ENSO Climate Outlook</span>
          </div>
          <div className="flex items-center gap-3">
            <span className="rounded-full bg-[#EAF5EC] px-3 py-1 text-xs font-bold text-[#14532D]">
              ENSO: {enso.status || 'Unavailable'}
            </span>
            {enso.oni_value != null && (
              <span className="text-xs text-[#64748B]">ONI: {enso.oni_value}°C</span>
            )}
          </div>
          <p className="text-sm text-[#172B24] leading-relaxed">
            {enso.summary || 'Seasonal ENSO outlook unavailable.'}
          </p>
          <div className="text-xs text-[#64748B]">
            Source: {enso.source || 'NOAA CPC'} • Updated: {enso.updated || '—'}
          </div>
        </div>
      </div>
    </div>
  )
}

const REQUEST_STATUS_STYLE = {
  pending: 'bg-[#FEF5E1] text-[#B45309] border-[#D97706]/30',
  assigned: 'bg-[#EAF5EC] text-[#14532D] border-[#198754]/30',
  in_progress: 'bg-[#FEF5E1] text-[#92400E] border-[#D97706]/40',
  resolved: 'bg-[#198754] text-white border-[#198754]',
  rejected: 'bg-[#FEF2F2] text-[#B91C1C] border-[#DC2626]/30',
}

function ExpertRequestsView({
  requests,
  expertsList,
  isAdmin,
  requestFilter,
  onFilterChange,
  requestSearch,
  onSearchChange,
  expandedRequestIds,
  onToggleExpand,
  selectedAssignments,
  onAssignmentChange,
  responseNotes,
  onResponseChange,
  updatingId,
  requestFeedback,
  onUpdateStatus,
  onPreviewImage,
}) {
  const statusCounts = {
    all: requests.length,
    pending: requests.filter((r) => r.status === 'pending').length,
    assigned: requests.filter((r) => r.status === 'assigned').length,
    in_progress: requests.filter((r) => r.status === 'in_progress').length,
    resolved: requests.filter((r) => r.status === 'resolved').length,
    rejected: requests.filter((r) => r.status === 'rejected').length,
  }

  const filtered = requests.filter((r) => {
    if (requestFilter !== 'all' && r.status !== requestFilter) return false
    const q = requestSearch.trim().toLowerCase()
    if (!q) return true
    return (
      (r.request_code || '').toLowerCase().includes(q) ||
      (r.full_name || '').toLowerCase().includes(q) ||
      (r.crop_name || '').toLowerCase().includes(q) ||
      (r.problem_category || '').toLowerCase().includes(q) ||
      (r.problem_description || '').toLowerCase().includes(q) ||
      (r.district || '').toLowerCase().includes(q)
    )
  })

  const filterTabs = [
    { id: 'all', label: 'All' },
    { id: 'pending', label: 'Pending' },
    { id: 'assigned', label: 'Assigned' },
    { id: 'in_progress', label: 'In Progress' },
    { id: 'resolved', label: 'Resolved' },
    { id: 'rejected', label: 'Rejected' },
  ]

  return (
    <div className="space-y-4">
      {/* Status Filter Bar & Search */}
      <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-3">
        <div className="flex flex-wrap gap-1.5">
          {filterTabs.map((tab) => {
            const active = requestFilter === tab.id
            return (
              <button
                key={tab.id}
                type="button"
                onClick={() => onFilterChange(tab.id)}
                className={`inline-flex items-center gap-1.5 rounded-xl px-3 py-1.5 text-xs font-semibold border transition-colors cursor-pointer ${
                  active
                    ? 'bg-[#198754] text-white border-[#198754]'
                    : 'bg-white text-[#172B24] border-[#DDE7DF] hover:bg-[#EAF5EC]'
                }`}
              >
                <span>{tab.label}</span>
                <span
                  className={`rounded-full px-1.5 py-0.2 text-[10px] ${
                    active ? 'bg-white/20 text-white' : 'bg-[#F8FBF8] text-[#64748B]'
                  }`}
                >
                  {statusCounts[tab.id]}
                </span>
              </button>
            )
          })}
        </div>

        <div className="relative w-full lg:w-80">
          <Search className="h-4 w-4 text-[#64748B] absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            type="text"
            value={requestSearch}
            onChange={(e) => onSearchChange(e.target.value)}
            placeholder="Search ID, crop, farmer, or issue..."
            className="w-full rounded-xl border border-[#DDE7DF] bg-white pl-10 pr-8 py-2 text-xs text-[#172B24] focus:outline-none focus:border-[#198754]"
          />
          {requestSearch && (
            <button
              type="button"
              onClick={() => onSearchChange('')}
              className="absolute right-2.5 top-1/2 -translate-y-1/2 text-[#64748B] cursor-pointer"
            >
              <X className="h-3.5 w-3.5" />
            </button>
          )}
        </div>
      </div>

      {requestFeedback && (
        <div className="rounded-xl border border-[#198754]/30 bg-[#EAF5EC] px-4 py-2.5 text-sm text-[#14532D] font-medium">
          {requestFeedback}
        </div>
      )}

      {filtered.length === 0 ? (
        <div className="bg-white border border-[#DDE7DF] rounded-2xl p-8 text-center text-sm text-[#64748B]">
          No expert requests match the selected filter.
        </div>
      ) : (
        filtered.map((r) => {
          const images = Array.isArray(r.image_urls) ? r.image_urls.filter(Boolean) : []
          const isExpanded = !!expandedRequestIds[r.id]
          const currentExpertId =
            selectedAssignments[r.id] !== undefined
              ? selectedAssignments[r.id]
              : r.assigned_expert_id || ''
          const statusStyle =
            REQUEST_STATUS_STYLE[r.status] || 'bg-[#EAF5EC] text-[#14532D] border-[#DDE7DF]'
          const submittedStr = r.created_at
            ? new Date(r.created_at).toLocaleString()
            : '—'

          return (
            <div
              key={r.id}
              className="bg-white border border-[#DDE7DF] rounded-2xl p-5 space-y-4"
            >
              {/* Top Summary Row */}
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div className="space-y-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="text-sm font-bold text-[#172B24]">
                      {r.request_code}
                    </span>
                    <span className="text-sm font-semibold text-[#14532D]">
                      • {r.crop_name} ({r.problem_category})
                    </span>
                    {images.length > 0 && (
                      <span className="inline-flex items-center gap-1 rounded-md bg-[#EAF5EC] px-2 py-0.5 text-[11px] font-semibold text-[#14532D]">
                        <ImageIcon className="h-3 w-3" />
                        {images.length} Photo{images.length > 1 ? 's' : ''}
                      </span>
                    )}
                  </div>
                  <div className="flex flex-wrap items-center gap-3 text-xs text-[#64748B]">
                    <span>{r.full_name || 'Farmer'}</span>
                    <span className="inline-flex items-center gap-1">
                      <Phone className="h-3 w-3" /> {r.phone}
                    </span>
                    <span className="inline-flex items-center gap-1">
                      <MapPin className="h-3 w-3" />
                      {[r.village, r.district, r.state].filter(Boolean).join(', ') || 'India'}
                    </span>
                    <span className="inline-flex items-center gap-1">
                      <Calendar className="h-3 w-3" /> {submittedStr}
                    </span>
                  </div>
                </div>

                <div className="flex items-center gap-2">
                  <span
                    className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1 text-xs font-bold uppercase ${statusStyle}`}
                  >
                    {r.status === 'resolved' && <CheckCircle2 className="h-3.5 w-3.5" />}
                    {r.status === 'in_progress' && <Clock className="h-3.5 w-3.5" />}
                    {r.status === 'assigned' && <UserCheck className="h-3.5 w-3.5" />}
                    {r.status.replace('_', ' ')}
                  </span>
                  <button
                    type="button"
                    onClick={() => onToggleExpand(r.id)}
                    className="inline-flex items-center gap-1 rounded-xl border border-[#DDE7DF] bg-[#F8FBF8] hover:bg-[#EAF5EC] px-3 py-1.5 text-xs font-semibold text-[#14532D] cursor-pointer"
                  >
                    <span>{isExpanded ? 'Hide Brief' : 'View Brief'}</span>
                    {isExpanded ? (
                      <ChevronUp className="h-3.5 w-3.5" />
                    ) : (
                      <ChevronDown className="h-3.5 w-3.5" />
                    )}
                  </button>
                </div>
              </div>

              {/* Complaint Description + Uploaded Images Preview */}
              <div className="grid grid-cols-1 md:grid-cols-12 gap-4 items-start">
                <div className={images.length > 0 ? 'md:col-span-8' : 'md:col-span-12'}>
                  <div className="text-[11px] font-semibold uppercase tracking-wide text-[#64748B] mb-1">
                    Farmer Complaint
                  </div>
                  <p className="text-sm text-[#172B24] bg-[#F8FBF8] rounded-xl p-3.5 border border-[#E5EDE7] leading-relaxed">
                    {r.problem_description}
                  </p>
                </div>

                {images.length > 0 && (
                  <div className="md:col-span-4">
                    <div className="text-[11px] font-semibold uppercase tracking-wide text-[#64748B] mb-1">
                      Uploaded Crop Image{images.length > 1 ? 's' : ''} (Click to zoom)
                    </div>
                    <div className="flex flex-wrap gap-2">
                      {images.map((url, idx) => (
                        <button
                          key={idx}
                          type="button"
                          onClick={() => onPreviewImage(url)}
                          className="group relative h-20 w-24 rounded-xl overflow-hidden border border-[#DDE7DF] bg-[#F8FBF8] cursor-pointer"
                        >
                          <img
                            src={url}
                            alt={`Crop complaint ${idx + 1}`}
                            className="h-full w-full object-cover group-hover:scale-105 transition-transform"
                          />
                        </button>
                      ))}
                    </div>
                  </div>
                )}
              </div>

              {/* Expanded Brief Details */}
              {isExpanded && (
                <div className="rounded-xl bg-[#F8FBF8] border border-[#DDE7DF] p-4 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3 text-xs">
                  <div>
                    <span className="text-[#64748B]">Farmer Name:</span>{' '}
                    <span className="font-semibold text-[#172B24]">{r.full_name || '—'}</span>
                  </div>
                  <div>
                    <span className="text-[#64748B]">Email:</span>{' '}
                    <span className="font-semibold text-[#172B24]">{r.email || '—'}</span>
                  </div>
                  <div>
                    <span className="text-[#64748B]">Assigned Expert:</span>{' '}
                    <span className="font-semibold text-[#14532D]">
                      {r.assigned_expert_name || 'Unassigned'}
                    </span>
                  </div>
                  <div>
                    <span className="text-[#64748B]">Crop:</span>{' '}
                    <span className="font-semibold text-[#172B24]">{r.crop_name}</span>
                  </div>
                  <div>
                    <span className="text-[#64748B]">Problem Category:</span>{' '}
                    <span className="font-semibold text-[#172B24]">{r.problem_category}</span>
                  </div>
                  <div>
                    <span className="text-[#64748B]">Location:</span>{' '}
                    <span className="font-semibold text-[#172B24]">
                      {[r.village, r.district, r.state].filter(Boolean).join(', ') || '—'}
                    </span>
                  </div>
                  {r.expert_response && (
                    <div className="sm:col-span-2 lg:col-span-3 pt-1 border-t border-[#E5EDE7]">
                      <span className="text-[#64748B]">Saved Expert Guidance: </span>
                      <span className="font-medium text-[#14532D]">{r.expert_response}</span>
                    </div>
                  )}
                </div>
              )}

              {/* Assignment + Response + Status Action Bar */}
              <div className="pt-2 border-t border-[#E5EDE7] space-y-3">
                {isAdmin && (
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="text-xs font-semibold text-[#172B24]">Assign Expert:</span>
                    <select
                      value={currentExpertId}
                      onChange={(e) => onAssignmentChange(r.id, e.target.value)}
                      className="rounded-xl border border-[#DDE7DF] bg-white px-3 py-1.5 text-xs font-medium text-[#172B24] focus:outline-none focus:border-[#198754] cursor-pointer"
                    >
                      <option value="">Select Expert / Admin...</option>
                      {expertsList.map((ex) => (
                        <option key={ex.id} value={ex.id}>
                          {ex.label}
                        </option>
                      ))}
                    </select>
                    <button
                      type="button"
                      disabled={updatingId === r.id || !currentExpertId}
                      onClick={() => onUpdateStatus(r.id, 'assigned', currentExpertId)}
                      className="inline-flex items-center gap-1.5 rounded-xl border border-[#198754] bg-[#EAF5EC] hover:bg-[#198754] hover:text-white disabled:opacity-50 px-3 py-1.5 text-xs font-semibold text-[#14532D] transition-colors cursor-pointer"
                    >
                      <UserCheck className="h-3.5 w-3.5" />
                      <span>Assign</span>
                    </button>
                    {r.assigned_expert_name && (
                      <span className="text-xs text-[#64748B]">
                        Currently: <strong className="text-[#14532D]">{r.assigned_expert_name}</strong>
                      </span>
                    )}
                  </div>
                )}

                <div className="flex flex-col lg:flex-row gap-3">
                  <textarea
                    rows={2}
                    placeholder="Write expert guidance or resolution notes for the farmer..."
                    value={responseNotes[r.id] ?? r.expert_response ?? ''}
                    onChange={(e) => onResponseChange(r.id, e.target.value)}
                    className="flex-1 rounded-xl border border-[#DDE7DF] px-3.5 py-2 text-sm focus:outline-none focus:border-[#198754]"
                  />
                  <div className="flex flex-wrap items-end gap-2">
                    <button
                      type="button"
                      disabled={updatingId === r.id || r.status === 'in_progress'}
                      onClick={() => onUpdateStatus(r.id, 'in_progress')}
                      className="inline-flex items-center gap-1.5 rounded-xl border border-[#D97706]/50 bg-[#FEF5E1] hover:bg-[#FDE68A]/70 disabled:opacity-50 px-3.5 py-2 text-xs font-semibold text-[#92400E] cursor-pointer"
                    >
                      <Clock className="h-3.5 w-3.5" />
                      <span>{r.status === 'in_progress' ? 'In Progress' : 'Mark In Progress'}</span>
                    </button>

                    <button
                      type="button"
                      disabled={updatingId === r.id || r.status === 'resolved'}
                      onClick={() => onUpdateStatus(r.id, 'resolved')}
                      className="inline-flex items-center gap-1.5 rounded-xl bg-[#198754] hover:bg-[#14532D] disabled:opacity-50 px-4 py-2 text-xs font-semibold text-white cursor-pointer"
                    >
                      {updatingId === r.id ? (
                        <Loader2 className="h-3.5 w-3.5 animate-spin" />
                      ) : (
                        <CheckCircle2 className="h-3.5 w-3.5" />
                      )}
                      <span>{r.status === 'resolved' ? 'Resolved' : 'Mark Resolved'}</span>
                    </button>

                    <button
                      type="button"
                      disabled={updatingId === r.id || r.status === 'rejected'}
                      onClick={() => onUpdateStatus(r.id, 'rejected')}
                      className="inline-flex items-center gap-1.5 rounded-xl border border-[#DC2626]/40 bg-white hover:bg-[#FEF2F2] disabled:opacity-50 px-3 py-2 text-xs font-semibold text-[#B91C1C] cursor-pointer"
                    >
                      <XCircle className="h-3.5 w-3.5" />
                      <span>Reject</span>
                    </button>
                  </div>
                </div>
              </div>
            </div>
          )
        })
      )}
    </div>
  )
}

function BreakdownCard({ title, items, emptyText }) {
  const max = Math.max(1, ...items.map((i) => i.count || 0))
  return (
    <div className="bg-white border border-[#DDE7DF] rounded-2xl p-5 space-y-3">
      <h3 className="text-sm font-bold text-[#172B24]">{title}</h3>
      {items.length === 0 ? (
        <p className="text-xs text-[#64748B] py-2">{emptyText}</p>
      ) : (
        <div className="space-y-2.5">
          {items.map((item) => {
            const pct = Math.max(6, Math.round((item.count / max) * 100))
            return (
              <div key={item.label} className="space-y-1">
                <div className="flex justify-between text-xs">
                  <span className="font-medium text-[#172B24] capitalize">{item.label}</span>
                  <span className="font-bold text-[#14532D]">{item.count}</span>
                </div>
                <div className="h-2 rounded-full bg-[#EAF5EC] overflow-hidden">
                  <div className="h-full bg-[#198754] rounded-full" style={{ width: `${pct}%` }} />
                </div>
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}

function StatCard({ label, value, sub, icon: Icon }) {
  const handleRoleChange = async (targetUserId, newRole) => {
    setRoleEditingId(targetUserId)
    setRoleFeedback('')
    setError('')
    try {
      const updated = await adminApi.updateUserRole(token, targetUserId, newRole)
      setFarmers((prev) =>
        prev.map((u) => (u.id === targetUserId ? { ...u, role: updated.role } : u))
      )
      setRoleFeedback(`Updated role to "${updated.role}".`)
      if (isAdmin) {
        const aRes = await adminApi.getAuditLogs(token)
        setAuditLogs(aRes?.logs || [])
      }
    } catch (err) {
      setError(err?.message || 'Failed to update user role.')
    } finally {
      setRoleEditingId(null)
    }
  }

  const handleBanSubmit = async (targetUser, shouldBan, reasonText = '') => {
    setBanBusyId(targetUser.id)
    setRoleFeedback('')
    setError('')
    try {
      const updated = await adminApi.updateUserBan(token, targetUser.id, shouldBan, reasonText)
      setFarmers((prev) =>
        prev.map((u) =>
          u.id === targetUser.id
            ? {
                ...u,
                is_banned: updated.is_banned,
                banned_at: updated.banned_at,
                banned_reason: updated.banned_reason,
              }
            : u
        )
      )
      setBanTarget(null)
      setBanReason('')
      setRoleFeedback(
        shouldBan
          ? `Permanently banned ${targetUser.full_name || targetUser.email}. Only a Super Admin can uplift this ban.`
          : `Ban uplifted for ${targetUser.full_name || targetUser.email}. They can now sign in again.`
      )
      if (isAdmin) {
        const aRes = await adminApi.getAuditLogs(token)
        setAuditLogs(aRes?.logs || [])
      }
    } catch (err) {
      setError(err?.message || 'Failed to update ban status.')
    } finally {
      setBanBusyId(null)
    }
  }

  const filterByQuery = (list, query) => {
    const q = query.trim().toLowerCase()
    if (!q) return list
    return list.filter(
      (u) =>
        (u.full_name || '').toLowerCase().includes(q) ||
        (u.email || '').toLowerCase().includes(q) ||
        (u.phone || '').toLowerCase().includes(q)
    )
  }

  const onlyFarmers = farmers.filter((u) => (u.role || 'farmer') === 'farmer')
  const authorityUsers = farmers
    .filter((u) => (u.role || 'farmer') !== 'farmer')
    .sort((a, b) => (AUTHORITY_RANK[a.role] || 99) - (AUTHORITY_RANK[b.role] || 99))

  const filteredFarmers = filterByQuery(onlyFarmers, farmerSearch)
  const filteredAuthorities = filterByQuery(authorityUsers, authoritySearch)

  return (
    <div className="bg-white border border-[#DDE7DF] rounded-2xl p-5 flex items-start justify-between">
      <div>
        <div className="text-xs font-medium text-[#64748B]">{label}</div>
        <div className="mt-1.5 text-2xl font-bold text-[#172B24]">{value}</div>
        {sub && <div className="mt-1 text-xs text-[#64748B]">{sub}</div>}
      </div>
      <div className="h-10 w-10 rounded-xl bg-[#EAF5EC] flex items-center justify-center text-[#198754]">
        <Icon className="h-5 w-5" />
      </div>
    </div>
  )
}
