import { useEffect, useState } from 'react'
import { Loader2 } from 'lucide-react'
import { AdminApiError, adminApi } from './lib/adminApi'
import { supabase } from './lib/supabase'
import { AccessDeniedPage } from './pages/AccessDeniedPage'
import { AdminDashboardPage } from './pages/AdminDashboardPage'
import { AdminLoginPage } from './pages/AdminLoginPage'

export default function App() {
  const [checkingSession, setCheckingSession] = useState(true)
  const [session, setSession] = useState(null)
  const [adminUser, setAdminUser] = useState(null)
  const [accessDenied, setAccessDenied] = useState(null)
  const [loginError, setLoginError] = useState('')

  const verifyAdminSession = async (nextSession) => {
    if (!nextSession?.access_token) {
      setSession(null)
      setAdminUser(null)
      setAccessDenied(null)
      return
    }
    try {
      const me = await adminApi.getMe(nextSession.access_token)
      setSession(nextSession)
      setAdminUser(me)
      setAccessDenied(null)
      setLoginError('')
    } catch (err) {
      if (err instanceof AdminApiError && err.status === 403) {
        setSession(nextSession)
        setAdminUser(null)
        setAccessDenied({
          email: nextSession.user?.email || '',
          role: 'farmer',
          message: err.message,
        })
      } else {
        setLoginError(err?.message || 'Unable to verify administrator role with backend.')
        await supabase.auth.signOut()
        setSession(null)
        setAdminUser(null)
      }
    }
  }

  useEffect(() => {
    let active = true

    const init = async () => {
      try {
        // Respect unchecked "Remember me" across browser restarts
        const remember = localStorage.getItem('ks_admin_remember')
        const ephemeral = sessionStorage.getItem('ks_admin_ephemeral')
        if (remember === null && ephemeral === null) {
          // Default clean initial state unless session was explicitly persisted
        }
        const { data } = await supabase.auth.getSession()
        if (!active) return
        if (data?.session) {
          await verifyAdminSession(data.session)
        }
      } finally {
        if (active) setCheckingSession(false)
      }
    }

    init()

    const { data: listener } = supabase.auth.onAuthStateChange(async (event, nextSession) => {
      if (!active) return
      if (event === 'SIGNED_OUT') {
        setSession(null)
        setAdminUser(null)
        setAccessDenied(null)
      } else if (event === 'TOKEN_REFRESHED' && nextSession) {
        setSession(nextSession)
      }
    })

    return () => {
      active = false
      listener?.subscription?.unsubscribe()
    }
  }, [])

  const handleLogout = async () => {
    localStorage.removeItem('ks_admin_remember')
    sessionStorage.removeItem('ks_admin_ephemeral')
    await supabase.auth.signOut()
    setSession(null)
    setAdminUser(null)
    setAccessDenied(null)
    setLoginError('')
  }

  if (checkingSession) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[#F8FBF8] text-[#198754]">
        <Loader2 className="h-7 w-7 animate-spin" />
      </div>
    )
  }

  if (accessDenied) {
    return (
      <AccessDeniedPage
        email={accessDenied.email}
        role={accessDenied.role}
        message={accessDenied.message}
        onSignOut={handleLogout}
      />
    )
  }

  if (session && adminUser) {
    return (
      <AdminDashboardPage
        session={session}
        adminUser={adminUser}
        onLogout={handleLogout}
      />
    )
  }

  return (
    <AdminLoginPage
      onAuthSuccess={verifyAdminSession}
      externalError={loginError}
    />
  )
}
