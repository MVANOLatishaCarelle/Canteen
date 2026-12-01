import { useState, type FormEvent } from "react"
import { Modal } from "../ui/Modal"
import { TextField, SelectField } from "../ui/Field"
import { Button } from "../ui/Button"
import { createUser, updateUser } from "../../api/users"
import { extractErrorMessage } from "../../api/client"
import { CREATED_AS_PHRASE, NEW_ACCOUNT_LABEL, ROLE_LABELS } from "../../lib/roles"
import type { User, UserRole } from "../../api/types"

const ROLE_ORDER: UserRole[] = ["EMPLOYEE", "MEAL_MANAGER", "ADMIN"]

interface UserFormModalProps {
  mode: "create" | "edit"
  user?: User
  defaultRole: UserRole
  currentUserId?: string
  onClose: () => void
  onSaved: (message: string) => void
  onError: (message: string) => void
}

export function UserFormModal({
  mode,
  user,
  defaultRole,
  currentUserId,
  onClose,
  onSaved,
  onError,
}: UserFormModalProps) {
  const isEditingSelf = mode === "edit" && user?.id === currentUserId

  const [email, setEmail] = useState(user?.email ?? "")
  const [password, setPassword] = useState("")
  const [role, setRole] = useState<UserRole>(user?.role ?? defaultRole)
  const [submitting, setSubmitting] = useState(false)

  const handleSubmit = async (event: FormEvent) => {
    event.preventDefault()
    setSubmitting(true)

    try {
      if (mode === "create") {
        await createUser({ email, password, role: defaultRole })
        onSaved(`${email} a été créé ${CREATED_AS_PHRASE[defaultRole]}.`)
      } else if (user) {
        const changes: { email?: string; role?: UserRole } = {}

        if (email !== user.email) changes.email = email
        if (!isEditingSelf && role !== user.role) changes.role = role

        if (Object.keys(changes).length === 0) {
          onClose()
          return
        }

        await updateUser(user.id, changes)
        onSaved(
          changes.role
            ? `${email} est désormais ${ROLE_LABELS[changes.role]}.`
            : "Compte mis à jour.",
        )
      }
    } catch (err) {
      onError(extractErrorMessage(err, "Impossible d'enregistrer ce compte."))
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <Modal
      open
      onClose={onClose}
      title={mode === "create" ? NEW_ACCOUNT_LABEL[defaultRole] : "Modifier le compte"}
      description={
        mode === "create"
          ? "Le mot de passe pourra être changé plus tard par la personne concernée."
          : undefined
      }
    >
      <form onSubmit={handleSubmit} className="space-y-4">
        <TextField
          label="Email"
          type="email"
          required
          autoFocus
          value={email}
          onChange={(event) => setEmail(event.target.value)}
          placeholder="prenom.nom@example.com"
        />

        {mode === "create" && (
          <TextField
            label="Mot de passe"
            type="password"
            required
            minLength={8}
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            placeholder="8 caractères minimum"
            hint="Communiquez-le à la personne concernée par un canal sûr."
          />
        )}

        {mode === "create" ? (
          <div className="rounded-lg bg-ink-50 px-3.5 py-2.5 text-sm text-ink-600">
            Rôle : <span className="font-semibold text-ink-900">{ROLE_LABELS[defaultRole]}</span>
          </div>
        ) : (
          <SelectField
            label="Rôle"
            value={role}
            disabled={isEditingSelf}
            onChange={(event) => setRole(event.target.value as UserRole)}
            hint={isEditingSelf ? "Vous ne pouvez pas modifier votre propre rôle." : undefined}
          >
            {ROLE_ORDER.map((value) => (
              <option key={value} value={value}>
                {ROLE_LABELS[value]}
              </option>
            ))}
          </SelectField>
        )}

        <div className="flex justify-end gap-2 pt-2">
          <Button type="button" variant="outline" onClick={onClose} disabled={submitting}>
            Annuler
          </Button>
          <Button type="submit" loading={submitting}>
            {mode === "create" ? "Créer le compte" : "Enregistrer"}
          </Button>
        </div>
      </form>
    </Modal>
  )
}
