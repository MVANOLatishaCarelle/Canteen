import { useEffect, useState, type FormEvent } from "react"
import { Fingerprint as FingerprintIcon, Trash2 } from "lucide-react"
import { Modal } from "../ui/Modal"
import { TextField } from "../ui/Field"
import { Button } from "../ui/Button"
import { PageSpinner, EmptyState } from "../ui/States"
import { ConfirmDialog } from "../ui/ConfirmDialog"
import { deleteFingerprint, enrollFingerprint, listFingerprints } from "../../api/employees"
import { extractErrorMessage } from "../../api/client"
import { formatDateTime } from "../../lib/format"
import type { Employee, Fingerprint } from "../../api/types"

interface FingerprintsModalProps {
  employee: Employee
  onClose: () => void
  onError: (message: string) => void
}

export function FingerprintsModal({ employee, onClose, onError }: FingerprintsModalProps) {
  const [fingerprints, setFingerprints] = useState<Fingerprint[]>([])
  const [loading, setLoading] = useState(true)

  const [code, setCode] = useState("")
  const [label, setLabel] = useState("")
  const [enrolling, setEnrolling] = useState(false)

  const [toDelete, setToDelete] = useState<Fingerprint | null>(null)
  const [deleting, setDeleting] = useState(false)

  const load = () => {
    setLoading(true)
    listFingerprints(employee.id)
      .then(setFingerprints)
      .catch((err) => onError(extractErrorMessage(err, "Impossible de charger les empreintes.")))
      .finally(() => setLoading(false))
  }

  useEffect(load, [employee.id])

  const handleEnroll = async (event: FormEvent) => {
    event.preventDefault()
    setEnrolling(true)

    try {
      await enrollFingerprint(employee.id, { fingerprint_code: code, label: label || undefined })
      setCode("")
      setLabel("")
      load()
    } catch (err) {
      onError(extractErrorMessage(err, "Impossible d'enrôler cette empreinte."))
    } finally {
      setEnrolling(false)
    }
  }

  const handleDelete = async () => {
    if (!toDelete) return
    setDeleting(true)

    try {
      await deleteFingerprint(employee.id, toDelete.id)
      setToDelete(null)
      load()
    } catch (err) {
      onError(extractErrorMessage(err, "Impossible de retirer cette empreinte."))
    } finally {
      setDeleting(false)
    }
  }

  return (
    <Modal
      open
      onClose={onClose}
      title={`Empreintes — ${employee.first_name} ${employee.last_name}`}
      description="Identifiants biométriques utilisés pour reconnaître cet employé au comptoir."
      width="md"
    >
      <div className="space-y-5">
        {loading ? (
          <PageSpinner />
        ) : fingerprints.length === 0 ? (
          <EmptyState icon={<FingerprintIcon className="h-6 w-6" />} title="Aucune empreinte enrôlée" />
        ) : (
          <ul className="divide-y divide-ink-100 rounded-xl border border-ink-100">
            {fingerprints.map((fp) => (
              <li key={fp.id} className="flex items-center justify-between gap-3 px-4 py-2.5">
                <div>
                  <p className="text-sm font-medium text-ink-900">{fp.label ?? "Sans libellé"}</p>
                  <p className="text-xs text-ink-400">Enrôlée le {formatDateTime(fp.created_at)}</p>
                </div>
                <Button
                  variant="ghost"
                  size="sm"
                  className="hover:bg-red-50 hover:text-red-600"
                  onClick={() => setToDelete(fp)}
                  title="Retirer"
                >
                  <Trash2 className="h-4 w-4" />
                </Button>
              </li>
            ))}
          </ul>
        )}

        <form onSubmit={handleEnroll} className="space-y-3 border-t border-ink-100 pt-4">
          <p className="text-sm font-semibold text-ink-700">Enrôler une nouvelle empreinte</p>
          <TextField
            label="Code du lecteur"
            required
            minLength={8}
            value={code}
            onChange={(event) => setCode(event.target.value)}
            hint="Fourni par le lecteur biométrique. Seul son empreinte SHA-256 est stockée."
          />
          <TextField
            label="Libellé (facultatif)"
            value={label}
            onChange={(event) => setLabel(event.target.value)}
            placeholder="Pouce droit"
          />
          <div className="flex justify-end gap-2 pt-1">
            <Button type="button" variant="outline" onClick={onClose}>
              Fermer
            </Button>
            <Button type="submit" loading={enrolling}>
              Enrôler
            </Button>
          </div>
        </form>
      </div>

      <ConfirmDialog
        open={toDelete !== null}
        title="Retirer cette empreinte ?"
        description="L'employé ne pourra plus être identifié avec ce doigt tant qu'une nouvelle empreinte n'est pas enrôlée."
        confirmLabel="Retirer"
        loading={deleting}
        onConfirm={handleDelete}
        onCancel={() => setToDelete(null)}
      />
    </Modal>
  )
}
