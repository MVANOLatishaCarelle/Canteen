import { forwardRef, type ButtonHTMLAttributes } from "react"
import clsx from "clsx"
import { Loader2 } from "lucide-react"

type Variant = "primary" | "secondary" | "ghost" | "danger" | "outline"
type Size = "sm" | "md" | "lg"

interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: Variant
  size?: Size
  loading?: boolean
}

const variantClasses: Record<Variant, string> = {
  primary:
    "bg-ember-600 text-white shadow-soft hover:bg-ember-700 focus-visible:outline-ember-600 disabled:bg-ember-300",
  secondary:
    "bg-ink-900 text-white shadow-soft hover:bg-ink-800 focus-visible:outline-ink-900 disabled:bg-ink-400",
  outline:
    "border border-ink-200 bg-white text-ink-700 hover:bg-ink-50 hover:border-ink-300 focus-visible:outline-ink-400",
  ghost: "text-ink-600 hover:bg-ink-100 focus-visible:outline-ink-300",
  danger:
    "bg-red-600 text-white shadow-soft hover:bg-red-700 focus-visible:outline-red-600 disabled:bg-red-300",
}

const sizeClasses: Record<Size, string> = {
  sm: "h-8 px-3 text-sm gap-1.5",
  md: "h-10 px-4 text-sm gap-2",
  lg: "h-12 px-6 text-base gap-2",
}

export const Button = forwardRef<HTMLButtonElement, ButtonProps>(
  ({ variant = "primary", size = "md", loading, disabled, className, children, ...props }, ref) => {
    return (
      <button
        ref={ref}
        disabled={disabled || loading}
        className={clsx(
          "inline-flex select-none items-center justify-center rounded-lg font-semibold transition-colors duration-150",
          "focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2",
          "disabled:cursor-not-allowed",
          variantClasses[variant],
          sizeClasses[size],
          className,
        )}
        {...props}
      >
        {loading && <Loader2 className="h-4 w-4 animate-spin" />}
        {children}
      </button>
    )
  },
)

Button.displayName = "Button"
