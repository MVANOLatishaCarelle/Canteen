import { NavLink } from "react-router-dom"
import clsx from "clsx"
import {
  LayoutDashboard,
  Users,
  IdCard,
  UtensilsCrossed,
  Wallet,
  FileBarChart,
  History,
  LogOut,
} from "lucide-react"
import { useAuth } from "../../context/AuthContext"
import { Avatar } from "../ui/Avatar"
import { ROLE_LABELS } from "../../lib/roles"

interface NavItem {
  to: string
  label: string
  icon: typeof LayoutDashboard
}

const MAIN_ITEMS: NavItem[] = [
  { to: "/", label: "Dashboard", icon: LayoutDashboard },
  { to: "/utilisateurs", label: "Utilisateurs", icon: Users },
  { to: "/employes", label: "Employés", icon: IdCard },
  { to: "/produits", label: "Produits", icon: UtensilsCrossed },
  { to: "/budgets", label: "Budgets", icon: Wallet },
  { to: "/rapports", label: "Rapports", icon: FileBarChart },
  { to: "/audit", label: "Audit", icon: History },
]

export function Sidebar() {
  const { user, logout } = useAuth()

  return (
    <aside className="flex h-screen w-64 shrink-0 flex-col bg-ink-950 text-ink-200">
      <div className="flex items-center gap-2.5 px-6 py-6">
        <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-ember-500 text-white shadow-soft">
          <UtensilsCrossed className="h-5 w-5" />
        </div>
        <p className="font-display text-lg italic text-white">Cantine</p>
      </div>

      <nav className="flex-1 space-y-6 overflow-y-auto px-3 pb-6">
        <div className="space-y-1">
          {MAIN_ITEMS.map((item) => (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.to === "/"}
              className={({ isActive }) =>
                clsx(
                  "flex items-center gap-3 rounded-lg px-3 py-2.5 text-sm font-medium transition-colors",
                  isActive
                    ? "bg-white/10 text-white"
                    : "text-ink-300 hover:bg-white/5 hover:text-white",
                )
              }
            >
              <item.icon className="h-[18px] w-[18px]" />
              {item.label}
            </NavLink>
          ))}
        </div>

      </nav>

      {user && (
        <div className="border-t border-white/5 p-4">
          <div className="flex items-center gap-3 rounded-xl bg-white/5 p-3">
            <Avatar email={user.email} role={user.role} size="sm" />
            <div className="min-w-0 flex-1">
              <p className="truncate text-sm font-semibold text-white">{user.email}</p>
              <p className="text-xs text-ink-400">{ROLE_LABELS[user.role]}</p>
            </div>
            <button
              onClick={logout}
              className="rounded-lg p-1.5 text-ink-400 transition-colors hover:bg-white/10 hover:text-white"
              title="Se déconnecter"
            >
              <LogOut className="h-4 w-4" />
            </button>
          </div>
        </div>
      )}
    </aside>
  )
}
