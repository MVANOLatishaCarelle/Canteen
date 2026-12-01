import clsx from "clsx"
import { initials } from "../../lib/format"
import type { UserRole } from "../../api/types"

const ROLE_AVATAR_CLASSES: Record<UserRole, string> = {
  EMPLOYEE: "bg-ink-200 text-ink-700",
  MEAL_MANAGER: "bg-leaf-200 text-leaf-800",
  ADMIN: "bg-ember-200 text-ember-800",
}

export function Avatar({
  email,
  role,
  size = "md",
}: {
  email: string
  role: UserRole
  size?: "sm" | "md"
}) {
  return (
    <div
      className={clsx(
        "flex shrink-0 items-center justify-center rounded-full font-bold",
        ROLE_AVATAR_CLASSES[role],
        size === "sm" ? "h-8 w-8 text-xs" : "h-10 w-10 text-sm",
      )}
    >
      {initials(email)}
    </div>
  )
}
