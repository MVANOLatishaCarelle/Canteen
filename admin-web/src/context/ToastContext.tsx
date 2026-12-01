import { createContext, useCallback, useContext, useState, type ReactNode } from "react"
import { CheckCircle2, XCircle, X } from "lucide-react"
import clsx from "clsx"

type ToastType = "success" | "error"

interface Toast {
  id: number
  type: ToastType
  message: string
}

interface ToastContextValue {
  notify: (type: ToastType, message: string) => void
  success: (message: string) => void
  error: (message: string) => void
}

const ToastContext = createContext<ToastContextValue | null>(null)

let nextId = 1

export function ToastProvider({ children }: { children: ReactNode }) {
  const [toasts, setToasts] = useState<Toast[]>([])

  const dismiss = useCallback((id: number) => {
    setToasts((current) => current.filter((toast) => toast.id !== id))
  }, [])

  const notify = useCallback(
    (type: ToastType, message: string) => {
      const id = nextId++
      setToasts((current) => [...current, { id, type, message }])
      window.setTimeout(() => dismiss(id), 4200)
    },
    [dismiss],
  )

  const value: ToastContextValue = {
    notify,
    success: (message) => notify("success", message),
    error: (message) => notify("error", message),
  }

  return (
    <ToastContext.Provider value={value}>
      {children}
      <div className="fixed bottom-5 right-5 z-[100] flex w-full max-w-sm flex-col gap-2">
        {toasts.map((toast) => (
          <div
            key={toast.id}
            className={clsx(
              "animate-slide-up flex items-start gap-3 rounded-xl border px-4 py-3 shadow-pop backdrop-blur-sm",
              toast.type === "success"
                ? "border-leaf-200 bg-leaf-50/95 text-leaf-800"
                : "border-ember-200 bg-white/95 text-ember-800",
            )}
            role="status"
          >
            {toast.type === "success" ? (
              <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-leaf-600" />
            ) : (
              <XCircle className="mt-0.5 h-5 w-5 shrink-0 text-ember-600" />
            )}
            <p className="flex-1 text-sm font-medium leading-snug">{toast.message}</p>
            <button
              onClick={() => dismiss(toast.id)}
              className="mt-0.5 shrink-0 rounded-full p-0.5 text-ink-400 hover:bg-black/5 hover:text-ink-600"
              aria-label="Fermer"
            >
              <X className="h-4 w-4" />
            </button>
          </div>
        ))}
      </div>
    </ToastContext.Provider>
  )
}

export function useToast(): ToastContextValue {
  const context = useContext(ToastContext)

  if (!context) {
    throw new Error("useToast doit être utilisé à l'intérieur de <ToastProvider>.")
  }

  return context
}
