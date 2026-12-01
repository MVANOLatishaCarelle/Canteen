import { AlertTriangle } from "lucide-react"
import { createPortal } from "react-dom"
import { Button } from "./Button"

interface ConfirmDialogProps {
  open: boolean
  title: string
  description: string
  confirmLabel?: string
  tone?: "danger" | "primary"
  loading?: boolean
  onConfirm: () => void
  onCancel: () => void
}

export function ConfirmDialog({
  open,
  title,
  description,
  confirmLabel = "Confirmer",
  tone = "danger",
  loading,
  onConfirm,
  onCancel,
}: ConfirmDialogProps) {
  if (!open) return null

  return createPortal(
    <div className="fixed inset-0 z-[60] flex items-center justify-center p-4">
      <div className="animate-fade-in absolute inset-0 bg-ink-950/40 backdrop-blur-[2px]" onClick={onCancel} />
      <div className="animate-scale-in relative w-full max-w-sm rounded-2xl bg-white p-6 shadow-pop">
        <div
          className={`flex h-11 w-11 items-center justify-center rounded-full ${
            tone === "danger" ? "bg-red-100 text-red-600" : "bg-ember-100 text-ember-600"
          }`}
        >
          <AlertTriangle className="h-5 w-5" />
        </div>
        <h2 className="mt-4 text-base font-bold text-ink-900">{title}</h2>
        <p className="mt-1.5 text-sm leading-relaxed text-ink-500">{description}</p>
        <div className="mt-6 flex justify-end gap-2">
          <Button variant="outline" size="sm" onClick={onCancel} disabled={loading}>
            Annuler
          </Button>
          <Button
            variant={tone === "danger" ? "danger" : "primary"}
            size="sm"
            onClick={onConfirm}
            loading={loading}
          >
            {confirmLabel}
          </Button>
        </div>
      </div>
    </div>,
    document.body,
  )
}
