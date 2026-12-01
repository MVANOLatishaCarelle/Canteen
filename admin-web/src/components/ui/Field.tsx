import { forwardRef, type InputHTMLAttributes, type ReactNode, type SelectHTMLAttributes } from "react"
import clsx from "clsx"
import { ChevronDown } from "lucide-react"

interface FieldShellProps {
  label: string
  error?: string
  hint?: string
  children: ReactNode
}

function FieldShell({ label, error, hint, children }: FieldShellProps) {
  return (
    <label className="block">
      <span className="mb-1.5 block text-sm font-medium text-ink-700">{label}</span>
      {children}
      {error ? (
        <span className="mt-1.5 block text-sm text-red-600">{error}</span>
      ) : hint ? (
        <span className="mt-1.5 block text-sm text-ink-400">{hint}</span>
      ) : null}
    </label>
  )
}

const inputBase =
  "h-10 w-full rounded-lg border bg-white px-3 text-sm text-ink-900 placeholder:text-ink-400 transition-colors focus:outline-none focus:ring-2 focus:ring-ember-500/30"

interface TextFieldProps extends InputHTMLAttributes<HTMLInputElement> {
  label: string
  error?: string
  hint?: string
}

export const TextField = forwardRef<HTMLInputElement, TextFieldProps>(
  ({ label, error, hint, className, ...props }, ref) => (
    <FieldShell label={label} error={error} hint={hint}>
      <input
        ref={ref}
        className={clsx(
          inputBase,
          error ? "border-red-300 focus:border-red-500" : "border-ink-200 focus:border-ember-500",
          className,
        )}
        {...props}
      />
    </FieldShell>
  ),
)
TextField.displayName = "TextField"

interface SelectFieldProps extends SelectHTMLAttributes<HTMLSelectElement> {
  label: string
  error?: string
  hint?: string
}

export const SelectField = forwardRef<HTMLSelectElement, SelectFieldProps>(
  ({ label, error, hint, className, children, ...props }, ref) => (
    <FieldShell label={label} error={error} hint={hint}>
      <div className="relative">
        <select
          ref={ref}
          className={clsx(
            inputBase,
            "appearance-none pr-9",
            error ? "border-red-300" : "border-ink-200 focus:border-ember-500",
            className,
          )}
          {...props}
        >
          {children}
        </select>
        <ChevronDown className="pointer-events-none absolute right-3 top-1/2 h-4 w-4 -translate-y-1/2 text-ink-400" />
      </div>
    </FieldShell>
  ),
)
SelectField.displayName = "SelectField"
