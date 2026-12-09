export function KisanSarthiLogo({ size = 40, light = false, showText = true }) {
  return (
    <div className="inline-flex items-center gap-3 select-none">
      <svg
        width={size}
        height={size}
        viewBox="0 0 64 64"
        fill="none"
        xmlns="http://www.w3.org/2000/svg"
        aria-hidden="true"
      >
        {/* Golden sun arc */}
        <path
          d="M14 35C14 24.5 22.1 16 32 16C41.9 16 50 24.5 50 35"
          stroke="#F59E0B"
          strokeWidth="3.5"
          strokeLinecap="round"
        />
        {/* Left & Right hills */}
        <path
          d="M8 46C16 39 27 40 38 49C26 53 14 52 8 46Z"
          fill={light ? '#EAF5EC' : '#14532D'}
        />
        <path
          d="M24 49C36 39 48 39 56 46C48 53 35 54 24 49Z"
          fill="#198754"
        />
        {/* Stem */}
        <path
          d="M32 47V24"
          stroke={light ? '#FFFFFF' : '#14532D'}
          strokeWidth="3.5"
          strokeLinecap="round"
        />
        {/* Sprouting leaves */}
        <path
          d="M32 35C25 35 19 30 18 24C24 24 30 28 32 35Z"
          fill={light ? '#EAF5EC' : '#198754'}
        />
        <path
          d="M32 33C39 33 45 28 46 22C40 22 34 26 32 33Z"
          fill="#198754"
        />
        <path
          d="M32 25C28 21 28 15 32 11C36 15 36 21 32 25Z"
          fill={light ? '#FFFFFF' : '#198754'}
        />
      </svg>

      {showText && (
        <div className="leading-tight">
          <div
            className={`text-lg font-bold tracking-tight ${
              light ? 'text-white' : 'text-[#14532D]'
            }`}
          >
            Kisan Sarthi
          </div>
          <div
            className={`text-xs italic ${
              light ? 'text-[#EAF5EC]' : 'text-[#64748B]'
            }`}
          >
            Har Kisan Ka Sarthi
          </div>
        </div>
      )}
    </div>
  )
}
