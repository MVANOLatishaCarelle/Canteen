import { useEffect, useState } from "react"
import {
  AlertTriangle,
  Fingerprint as FingerprintIcon,
  Mail,
  Pencil,
  Phone,
  Plus,
  Power,
  PowerOff,
  RefreshCw,
  Search,
  Users as UsersIcon,
} from "lucide-react"
import { AdminLayout } from "../components/layout/AdminLayout"
import { Card } from "../components/ui/Card"
import { Button } from "../components/ui/Button"
import { StatusBadge } from "../components/ui/Badge"
import { EmptyState, PageSpinner } from "../components/ui/States"
import { ConfirmDialog } from "../components/ui/ConfirmDialog"
import { EmployeeFormModal } from "../components/employees/EmployeeFormModal"
import { FingerprintsModal } from "../components/employees/FingerprintsModal"
import { useToast } from "../context/ToastContext"
import { listEmployees, setEmployeeActive } from "../api/employees"
import { extractErrorMessage } from "../api/client"
import type { Employee } from "../api/types"

type StatusFilter = "ALL" | "ACTIVE" | "INACTIVE"

export function EmployeesPage() {
  const toast = useToast()

  const [search, setSearch] = useState("")
  const [debouncedSearch, setDebouncedSearch] = useState("")
  const [statusFilter, setStatusFilter] = useState<StatusFilter>("ALL")

  const [employees, setEmployees] = useState<Employee[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const [formState, setFormState] = useState<{ mode: "create" | "edit"; employee?: Employee } | null>(null)
  const [fingerprintsFor, setFingerprintsFor] = useState<Employee | null>(null)
  const [statusTarget, setStatusTarget] = useState<{ employee: Employee; nextActive: boolean } | null>(null)
  const [statusLoading, setStatusLoading] = useState(false)

  useEffect(() => {
    const id = window.setTimeout(() => setDebouncedSearch(search.trim()), 300)
    return () => window.clearTimeout(id)
  }, [search])

  const load = () => {
    setLoading(true)
    setError(null)

    listEmployees({
      search: debouncedSearch || undefined,
      is_active: statusFilter === "ALL" ? undefined : statusFilter === "ACTIVE",
      limit: 200,
    })
      .then(setEmployees)
      .catch((err) => setError(extractErrorMessage(err, "Impossible de charger les employés.")))
      .finally(() => setLoading(false))
  }

  useEffect(load, [debouncedSearch, statusFilter])

  const handleToggleStatus = async () => {
    if (!statusTarget) return
    setStatusLoading(true)

    try {
      await setEmployeeActive(statusTarget.employee.id, statusTarget.nextActive)
      toast.success(
        statusTarget.nextActive
          ? `${statusTarget.employee.first_name} ${statusTarget.employee.last_name} a été réactivé(e).`
          : `${statusTarget.employee.first_name} ${statusTarget.employee.last_name} a été désactivé(e).`,
      )
      setStatusTarget(null)
      load()
    } catch (err) {
      toast.error(extractErrorMessage(err, "Action impossible."))
    } finally {
      setStatusLoading(false)
    }
  }

  return (
    <AdminLayout title="Employés" description="Gérez les informations et le statut des employés du réfectoire.">
      <div className="space-y-5">
        <Card>
          <div className="flex flex-col gap-4 border-b border-ink-100 px-6 py-5 sm:flex-row sm:items-center sm:justify-between">
            <div>
              <h2 className="font-semibold text-ink-900">Employés</h2>
              <p className="mt-0.5 text-sm text-ink-500">
                Matricule, coordonnées, département et empreintes biométriques.
              </p>
            </div>
            <Button onClick={() => setFormState({ mode: "create" })}>
              <Plus className="h-4 w-4" />
              Nouvel employé
            </Button>
          </div>

          <div className="flex flex-col gap-3 border-b border-ink-100 px-6 py-4 sm:flex-row sm:items-center">
            <div className="relative flex-1 sm:max-w-xs">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-ink-400" />
              <input
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Nom, matricule, département…"
                className="h-9 w-full rounded-lg border border-ink-200 bg-white pl-9 pr-3 text-sm text-ink-900 placeholder:text-ink-400 focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
              />
            </div>
            <div className="flex gap-1.5">
              {(
                [
                  { key: "ALL", label: "Tous" },
                  { key: "ACTIVE", label: "Actifs" },
                  { key: "INACTIVE", label: "Désactivés" },
                ] as const
              ).map((option) => (
                <button
                  key={option.key}
                  onClick={() => setStatusFilter(option.key)}
                  className={`rounded-lg px-3 py-1.5 text-sm font-medium transition-colors ${
                    statusFilter === option.key
                      ? "bg-ink-900 text-white"
                      : "text-ink-500 hover:bg-ink-100"
                  }`}
                >
                  {option.label}
                </button>
              ))}
            </div>
          </div>

          {loading ? (
            <PageSpinner />
          ) : error ? (
            <div className="flex flex-col items-center gap-3 px-6 py-14 text-center">
              <AlertTriangle className="h-8 w-8 text-red-500" />
              <p className="font-semibold text-ink-700">{error}</p>
              <Button variant="outline" size="sm" onClick={load}>
                <RefreshCw className="h-4 w-4" />
                Réessayer
              </Button>
            </div>
          ) : employees.length === 0 ? (
            <EmptyState
              icon={<UsersIcon className="h-6 w-6" />}
              title="Aucun employé ne correspond"
              description={
                debouncedSearch || statusFilter !== "ALL"
                  ? "Essayez d'ajuster la recherche ou le filtre."
                  : "Ajoutez le premier employé du réfectoire."
              }
            />
          ) : (
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-ink-100 text-left text-xs font-semibold uppercase tracking-wide text-ink-500">
                  <th className="px-6 py-3">Employé</th>
                  <th className="px-6 py-3">Département</th>
                  <th className="px-6 py-3">Contact</th>
                  <th className="px-6 py-3">Statut</th>
                  <th className="px-6 py-3 text-right">Actions</th>
                </tr>
              </thead>
              <tbody>
                {employees.map((employee) => (
                  <tr key={employee.id} className="border-b border-ink-50 last:border-0 hover:bg-ink-50/60">
                    <td className="px-6 py-3.5">
                      <p className="font-medium text-ink-900">
                        {employee.first_name} {employee.last_name}
                      </p>
                      <p className="text-xs text-ink-400">
                        {employee.employee_code}
                        {!employee.has_account && " · sans compte (empreinte seule)"}
                      </p>
                    </td>
                    <td className="px-6 py-3.5 text-ink-600">{employee.department ?? "—"}</td>
                    <td className="px-6 py-3.5">
                      <div className="space-y-0.5 text-xs text-ink-500">
                        {employee.phone && (
                          <p className="flex items-center gap-1.5">
                            <Phone className="h-3.5 w-3.5" /> {employee.phone}
                          </p>
                        )}
                        {employee.email && (
                          <p className="flex items-center gap-1.5">
                            <Mail className="h-3.5 w-3.5" /> {employee.email}
                          </p>
                        )}
                        {!employee.phone && !employee.email && "—"}
                      </div>
                    </td>
                    <td className="px-6 py-3.5">
                      <StatusBadge active={employee.is_active} />
                    </td>
                    <td className="px-6 py-3.5">
                      <div className="flex justify-end gap-1.5">
                        <Button
                          variant="ghost"
                          size="sm"
                          onClick={() => setFingerprintsFor(employee)}
                          title="Empreintes biométriques"
                        >
                          <FingerprintIcon className="h-4 w-4" />
                        </Button>
                        <Button
                          variant="ghost"
                          size="sm"
                          onClick={() => setFormState({ mode: "edit", employee })}
                          title="Modifier"
                        >
                          <Pencil className="h-4 w-4" />
                        </Button>
                        <Button
                          variant="ghost"
                          size="sm"
                          title={employee.is_active ? "Désactiver" : "Réactiver"}
                          className={
                            employee.is_active
                              ? "hover:bg-red-50 hover:text-red-600"
                              : "hover:bg-leaf-50 hover:text-leaf-700"
                          }
                          onClick={() =>
                            setStatusTarget({ employee, nextActive: !employee.is_active })
                          }
                        >
                          {employee.is_active ? <PowerOff className="h-4 w-4" /> : <Power className="h-4 w-4" />}
                        </Button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </Card>
      </div>

      {formState && (
        <EmployeeFormModal
          mode={formState.mode}
          employee={formState.employee}
          onClose={() => setFormState(null)}
          onSaved={(message) => {
            toast.success(message)
            setFormState(null)
            load()
          }}
          onError={(message) => toast.error(message)}
        />
      )}

      {fingerprintsFor && (
        <FingerprintsModal
          employee={fingerprintsFor}
          onClose={() => setFingerprintsFor(null)}
          onError={(message) => toast.error(message)}
        />
      )}

      <ConfirmDialog
        open={statusTarget !== null}
        tone={statusTarget?.nextActive ? "primary" : "danger"}
        title={statusTarget?.nextActive ? "Réactiver cet employé ?" : "Désactiver cet employé ?"}
        description={
          statusTarget?.nextActive
            ? `${statusTarget?.employee.first_name} ${statusTarget?.employee.last_name} redeviendra actif.`
            : `${statusTarget?.employee.first_name} ${statusTarget?.employee.last_name} ne pourra plus être servi au comptoir tant qu'il/elle n'est pas réactivé(e).`
        }
        confirmLabel={statusTarget?.nextActive ? "Réactiver" : "Désactiver"}
        loading={statusLoading}
        onConfirm={handleToggleStatus}
        onCancel={() => setStatusTarget(null)}
      />
    </AdminLayout>
  )
}
