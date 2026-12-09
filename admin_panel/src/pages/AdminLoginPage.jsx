import { useState } from 'react'
import {
  AlertCircle,
  ArrowRight,
  CheckCircle2,
  Eye,
  EyeOff,
  Leaf,
  Loader2,
  Lock,
  Mail,
  ShieldCheck,
  Sprout,
} from 'lucide-react'
import heroImage from '../assets/indian_agriculture_hero.jpg'
import { KisanSarthiLogo } from '../components/KisanSarthiLogo'
import { supabase } from '../lib/supabase'

export function AdminLoginPage({ onAuthSuccess, externalError = '' }) {
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
  const [rememberMe, setRememberMe] = useState(true)
  const [submitting, setSubmitting] = useState(false)
  const [errorMsg, setErrorMsg] = useState(externalError)

  // Password recovery state
  const [forgotMode, setForgotMode] = useState(false)
  const [resetEmail, setResetEmail] = useState('')
  const [resetBusy, setResetBusy] = useState(false)
  const [resetSuccess, setResetSuccess] = useState('')
  const [resetError, setResetError] = useState('')

  const handleLogin = async (e) => {
    e.preventDefault()
    setErrorMsg('')

    const cleanEmail = email.trim()
    if (!cleanEmail || !cleanEmail.includes('@')) {
      setErrorMsg('Please enter a valid administrator email address.')
      return
    }
    if (!password) {
      setErrorMsg('Please enter your password.')
      return
    }

    setSubmitting(true)
    try {
      if (rememberMe) {
        localStorage.setItem('ks_admin_remember', 'true')
        sessionStorage.removeItem('ks_admin_ephemeral')
      } else {
        localStorage.removeItem('ks_admin_remember')
        sessionStorage.setItem('ks_admin_ephemeral', 'true')
      }

      const { data, error } = await supabase.auth.signInWithPassword({
        email: cleanEmail,
        password,
      })

      if (error) {
        setErrorMsg(
          error.message === 'Invalid login credentials'
            ? 'Invalid email address or password. Please verify your credentials.'
            : error.message
        )
        return
      }

      if (data?.session) {
        await onAuthSuccess(data.session)
      }
    } catch (err) {
      setErrorMsg(err?.message || 'Unable to sign in. Please check your connection.')
    } finally {
      setSubmitting(false)
    }
  }

  const handleResetPassword = async (e) => {
    e.preventDefault()
    setResetError('')
    setResetSuccess('')

    const targetEmail = resetEmail.trim()
    if (!targetEmail || !targetEmail.includes('@')) {
      setResetError('Enter a valid email address to receive a recovery link.')
      return
    }

    setResetBusy(true)
    try {
      const { error } = await supabase.auth.resetPasswordForEmail(targetEmail, {
        redirectTo: `${window.location.origin}/`,
      })
      if (error) {
        setResetError(error.message)
      } else {
        setResetSuccess(
          'If an authorized account exists for this email, a password recovery link has been sent.'
        )
      }
    } catch (err) {
      setResetError(err?.message || 'Unable to send recovery email.')
    } finally {
      setResetBusy(false)
    }
  }

  return (
    <div className="min-h-screen lg:h-screen w-full flex flex-col lg:flex-row bg-[#F8FBF8] lg:overflow-hidden">
      {/* Left Section (~55%): Branding & Realistic Indian Agriculture Visual */}
      <section className="relative lg:w-[55%] min-h-[340px] lg:h-full flex flex-col justify-between overflow-hidden bg-[#14532D]">
        <img
          src={heroImage}
          alt="Early morning sunrise over green Indian agricultural fields"
          className="absolute inset-0 h-full w-full object-cover object-center"
        />
        {/* Solid translucent overlay — no CSS gradients per visual system rules */}
        <div className="absolute inset-0 bg-[#14532D]/72" />

        {/* Subtle decorative corner agricultural frame */}
        <div className="relative z-10 flex items-center justify-between px-8 pt-8 lg:px-12 lg:pt-10">
          <KisanSarthiLogo size={46} light />
          <div className="hidden sm:inline-flex items-center gap-2 rounded-full border border-white/25 bg-[#14532D]/70 px-3.5 py-1.5 text-xs font-medium text-[#EAF5EC]">
            <ShieldCheck className="h-3.5 w-3.5 text-[#EAF5EC]" />
            <span>Administration Portal</span>
          </div>
        </div>

        {/* Center Hero Copy */}
        <div className="relative z-10 px-8 py-8 lg:px-12 max-w-2xl">
          <div className="inline-flex items-center gap-2 rounded-md border border-white/20 bg-white/10 px-3 py-1 text-xs font-medium tracking-wide text-[#EAF5EC] mb-5">
            <Sprout className="h-3.5 w-3.5" />
            <span>AGRICULTURAL GOVERNANCE &amp; ADVISORY</span>
          </div>
          <h1 className="text-3xl sm:text-4xl xl:text-[42px] font-bold tracking-tight text-white leading-[1.16]">
            Empowering Agriculture Through Technology
          </h1>
          <p className="mt-4 text-base xl:text-[17px] text-[#EAF5EC] leading-relaxed max-w-xl">
            A smarter platform to manage farmers, agricultural knowledge and expert assistance.
          </p>
        </div>

        {/* Subtle decorative footer strip */}
        <div className="relative z-10 px-8 pb-7 lg:px-12 lg:pb-9">
          <div className="flex flex-wrap items-center gap-6 border-t border-white/20 pt-5 text-xs text-[#EAF5EC]/90">
            <span className="inline-flex items-center gap-2">
              <Leaf className="h-4 w-4 text-[#EAF5EC]" />
              Crop &amp; Soil Knowledge Base
            </span>
            <span className="inline-flex items-center gap-2">
              <Sprout className="h-4 w-4 text-[#EAF5EC]" />
              Expert Extension Network
            </span>
          </div>
        </div>
      </section>

      {/* Right Section (~45%): Clean Login Panel */}
      <main className="lg:w-[45%] flex-1 flex flex-col justify-between bg-[#F8FBF8] px-6 py-8 sm:px-10 lg:px-14 lg:py-10">
        <div className="hidden lg:block h-4" />

        <div className="w-full max-w-[420px] mx-auto bg-white border border-[#DDE7DF] rounded-2xl shadow-sm p-8 sm:p-9">
          {/* Small Kisan Sarthi Logo */}
          <div className="mb-6">
            <KisanSarthiLogo size={38} />
          </div>

          {!forgotMode ? (
            <>
              <h2 className="text-2xl font-bold text-[#172B24] tracking-tight">
                Welcome Back, Admin
              </h2>
              <p className="mt-1.5 text-sm text-[#64748B]">
                Sign in to access your administration dashboard.
              </p>

              {(errorMsg || externalError) && (
                <div
                  role="alert"
                  className="mt-5 flex items-start gap-2.5 rounded-xl border border-[#DC2626]/25 bg-[#FEF2F2] px-3.5 py-3 text-sm text-[#B91C1C]"
                >
                  <AlertCircle className="h-4 w-4 shrink-0 mt-0.5" />
                  <span>{errorMsg || externalError}</span>
                </div>
              )}

              <form onSubmit={handleLogin} className="mt-6 space-y-4" noValidate>
                <div>
                  <label
                    htmlFor="admin-email"
                    className="block text-sm font-medium text-[#172B24] mb-1.5"
                  >
                    Email Address
                  </label>
                  <div className="relative">
                    <Mail className="h-4 w-4 text-[#64748B] absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
                    <input
                      id="admin-email"
                      type="email"
                      autoComplete="email"
                      value={email}
                      onChange={(e) => setEmail(e.target.value)}
                      placeholder="Enter your admin email"
                      className="w-full rounded-xl border border-[#DDE7DF] bg-white pl-10 pr-4 py-2.5 text-sm text-[#172B24] placeholder:text-[#94A3B8] focus:outline-none focus:border-[#198754] focus:ring-2 focus:ring-[#EAF5EC] transition-colors"
                    />
                  </div>
                </div>

                <div>
                  <label
                    htmlFor="admin-password"
                    className="block text-sm font-medium text-[#172B24] mb-1.5"
                  >
                    Password
                  </label>
                  <div className="relative">
                    <Lock className="h-4 w-4 text-[#64748B] absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
                    <input
                      id="admin-password"
                      type={showPassword ? 'text' : 'password'}
                      autoComplete="current-password"
                      value={password}
                      onChange={(e) => setPassword(e.target.value)}
                      placeholder="Enter your password"
                      className="w-full rounded-xl border border-[#DDE7DF] bg-white pl-10 pr-10 py-2.5 text-sm text-[#172B24] placeholder:text-[#94A3B8] focus:outline-none focus:border-[#198754] focus:ring-2 focus:ring-[#EAF5EC] transition-colors"
                    />
                    <button
                      type="button"
                      onClick={() => setShowPassword((prev) => !prev)}
                      aria-label={showPassword ? 'Hide password' : 'Show password'}
                      className="absolute right-3 top-1/2 -translate-y-1/2 text-[#64748B] hover:text-[#172B24] p-1"
                    >
                      {showPassword ? (
                        <EyeOff className="h-4 w-4" />
                      ) : (
                        <Eye className="h-4 w-4" />
                      )}
                    </button>
                  </div>
                </div>

                <div className="flex items-center justify-between pt-0.5">
                  <label className="inline-flex items-center gap-2 text-sm text-[#172B24] cursor-pointer select-none">
                    <input
                      type="checkbox"
                      checked={rememberMe}
                      onChange={(e) => setRememberMe(e.target.checked)}
                      className="h-4 w-4 rounded border-[#DDE7DF] accent-[#198754] cursor-pointer"
                    />
                    <span>Remember me</span>
                  </label>

                  <button
                    type="button"
                    onClick={() => {
                      setResetEmail(email)
                      setResetError('')
                      setResetSuccess('')
                      setForgotMode(true)
                    }}
                    className="text-sm font-medium text-[#198754] hover:text-[#14532D] transition-colors cursor-pointer"
                  >
                    Forgot Password?
                  </button>
                </div>

                <button
                  type="submit"
                  disabled={submitting}
                  className="w-full mt-2 inline-flex items-center justify-center gap-2 rounded-xl bg-[#198754] hover:bg-[#14532D] disabled:opacity-65 px-5 py-3 text-sm font-semibold text-white transition-colors cursor-pointer"
                >
                  {submitting ? (
                    <>
                      <Loader2 className="h-4 w-4 animate-spin" />
                      <span>Verifying Credentials...</span>
                    </>
                  ) : (
                    <>
                      <span>Sign In to Dashboard</span>
                      <ArrowRight className="h-4 w-4" />
                    </>
                  )}
                </button>
              </form>

              <div className="mt-6 flex items-center justify-center gap-2 rounded-xl bg-[#EAF5EC] border border-[#DDE7DF] px-3.5 py-2.5 text-xs font-medium text-[#14532D]">
                <Lock className="h-3.5 w-3.5 shrink-0" />
                <span>Secure access for authorized administrators only.</span>
              </div>
            </>
          ) : (
            <>
              <h2 className="text-xl font-bold text-[#172B24] tracking-tight">
                Reset Administrator Password
              </h2>
              <p className="mt-1.5 text-sm text-[#64748B]">
                Enter your registered email address to receive a password recovery link.
              </p>

              {resetError && (
                <div className="mt-4 flex items-start gap-2 rounded-xl border border-[#DC2626]/25 bg-[#FEF2F2] px-3.5 py-2.5 text-sm text-[#B91C1C]">
                  <AlertCircle className="h-4 w-4 shrink-0 mt-0.5" />
                  <span>{resetError}</span>
                </div>
              )}

              {resetSuccess && (
                <div className="mt-4 flex items-start gap-2 rounded-xl border border-[#198754]/30 bg-[#EAF5EC] px-3.5 py-2.5 text-sm text-[#14532D]">
                  <CheckCircle2 className="h-4 w-4 shrink-0 mt-0.5" />
                  <span>{resetSuccess}</span>
                </div>
              )}

              <form onSubmit={handleResetPassword} className="mt-5 space-y-4">
                <div>
                  <label
                    htmlFor="reset-email"
                    className="block text-sm font-medium text-[#172B24] mb-1.5"
                  >
                    Email Address
                  </label>
                  <div className="relative">
                    <Mail className="h-4 w-4 text-[#64748B] absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
                    <input
                      id="reset-email"
                      type="email"
                      value={resetEmail}
                      onChange={(e) => setResetEmail(e.target.value)}
                      placeholder="Enter your admin email"
                      className="w-full rounded-xl border border-[#DDE7DF] bg-white pl-10 pr-4 py-2.5 text-sm text-[#172B24] placeholder:text-[#94A3B8] focus:outline-none focus:border-[#198754] focus:ring-2 focus:ring-[#EAF5EC]"
                    />
                  </div>
                </div>

                <button
                  type="submit"
                  disabled={resetBusy}
                  className="w-full inline-flex items-center justify-center gap-2 rounded-xl bg-[#198754] hover:bg-[#14532D] disabled:opacity-65 px-5 py-2.5 text-sm font-semibold text-white transition-colors cursor-pointer"
                >
                  {resetBusy ? (
                    <>
                      <Loader2 className="h-4 w-4 animate-spin" />
                      <span>Sending Link...</span>
                    </>
                  ) : (
                    <span>Send Recovery Link</span>
                  )}
                </button>

                <button
                  type="button"
                  onClick={() => setForgotMode(false)}
                  className="w-full rounded-xl border border-[#DDE7DF] bg-white hover:bg-[#F8FBF8] px-4 py-2.5 text-sm font-medium text-[#172B24] transition-colors cursor-pointer"
                >
                  Back to Sign In
                </button>
              </form>
            </>
          )}
        </div>

        {/* Footer */}
        <footer className="text-center text-xs text-[#64748B] pt-4">
          &copy; 2026 Kisan Sarthi. All rights reserved.
        </footer>
      </main>
    </div>
  )
}
