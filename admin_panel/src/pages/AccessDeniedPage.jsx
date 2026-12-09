import { ShieldAlert, LogOut } from 'lucide-react'
import { KisanSarthiLogo } from '../components/KisanSarthiLogo'

export function AccessDeniedPage({ email, role, message, onSignOut }) {
  return (
    <div className="min-h-screen w-full flex flex-col items-center justify-center bg-[#F8FBF8] px-6">
      <div className="w-full max-w-md bg-white border border-[#DDE7DF] rounded-2xl shadow-sm p-8 text-center">
        <div className="flex justify-center mb-5">
          <KisanSarthiLogo size={38} />
        </div>

        <div className="mx-auto mb-4 flex h-14 w-14 items-center justify-center rounded-full bg-[#FEF2F2] border border-[#DC2626]/20">
          <ShieldAlert className="h-7 w-7 text-[#B91C1C]" />
        </div>

        <h1 className="text-xl font-bold text-[#172B24]">Access Denied</h1>
        <p className="mt-2 text-sm text-[#64748B] leading-relaxed">
          {message ||
            'Your account does not have administrator or agricultural expert permissions to access the Kisan Sarthi Admin Panel.'}
        </p>

        {(email || role) && (
          <div className="mt-4 rounded-xl bg-[#F8FBF8] border border-[#DDE7DF] px-4 py-3 text-xs text-[#172B24] space-y-1">
            {email && (
              <div>
                Signed in as: <span className="font-semibold">{email}</span>
              </div>
            )}
            {role && (
              <div>
                Assigned Role: <span className="font-semibold uppercase">{role}</span>
              </div>
            )}
          </div>
        )}

        <button
          type="button"
          onClick={onSignOut}
          className="mt-6 w-full inline-flex items-center justify-center gap-2 rounded-xl bg-[#198754] hover:bg-[#14532D] px-5 py-2.5 text-sm font-semibold text-white transition-colors cursor-pointer"
        >
          <LogOut className="h-4 w-4" />
          <span>Sign Out &amp; Return to Login</span>
        </button>
      </div>
    </div>
  )
}
