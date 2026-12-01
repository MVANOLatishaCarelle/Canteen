import { useState, type FormEvent } from "react"
import { Modal } from "../ui/Modal"
import { TextField } from "../ui/Field"
import { Button } from "../ui/Button"
import { DepartmentField } from "./DepartmentField"
import { createEmployee, updateEmployee } from "../../api/employees"
import { extractErrorMessage } from "../../api/client"
import type { Employee } from "../../api/types"

interface EmployeeFormModalProps {
  mode: "create" | "edit"
  employee?: Employee
  onClose: () => void
  onSaved: (message: string) => void
  onError: (message: string) => void
}

export function EmployeeFormModal({ mode, employee, onClose, onSaved, onError }: EmployeeFormModalProps) {
  const [firstName, setFirstName] = useState(employee?.first_name ?? "")
  const [lastName, setLastName] = useState(employee?.last_name ?? "")
  const [employeeCode, setEmployeeCode] = useState(employee?.employee_code ?? "")
  const [departmentId, setDepartmentId] = useState(employee?.department_id ?? "")
  const [phone, setPhone] = useState(employee?.phone ?? "")
  const [email, setEmail] = useState(employee?.email ?? "")
  const [submitting, setSubmitting] = useState(false)

  const handleSubmit = async (event: FormEvent) => {
    event.preventDefault()
    setSubmitting(true)

    try {
      if (mode === "create") {
        await createEmployee({
          first_name: firstName,
          last_name: lastName,
          employee_code: employeeCode,
          department_id: departmentId || undefined,
          phone: phone || undefined,
          email: email || undefined,
        })
        onSaved(`${firstName} ${lastName} a été ajouté(e).`)
      } else if (employee) {
        const changes: Record<string, string | null> = {}

        if (firstName !== employee.first_name) changes.first_name = firstName
        if (lastName !== employee.last_name) changes.last_name = lastName
        if (employeeCode !== employee.employee_code) changes.employee_code = employeeCode
        if (departmentId !== (employee.department_id ?? "")) changes.department_id = departmentId || null
        if (phone !== (employee.phone ?? "")) changes.phone = phone || null
        if (email !== (employee.email ?? "")) changes.email = email || null

        if (Object.keys(changes).length === 0) {
          onClose()
          return
        }

        await updateEmployee(employee.id, changes)
        onSaved("Employé mis à jour.")
      }
    } catch (err) {
      onError(extractErrorMessage(err, "Impossible d'enregistrer cet employé."))
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <Modal
      open
      onClose={onClose}
      title={mode === "create" ? "Nouvel employé" : "Modifier l'employé"}
      width="md"
    >
      <form onSubmit={handleSubmit} className="space-y-4">
        <div className="grid grid-cols-2 gap-4">
          <TextField
            label="Prénom"
            required
            autoFocus
            value={firstName}
            onChange={(event) => setFirstName(event.target.value)}
          />
          <TextField
            label="Nom"
            required
            value={lastName}
            onChange={(event) => setLastName(event.target.value)}
          />
        </div>

        <div className="grid grid-cols-2 gap-4">
          <TextField
            label="Matricule"
            required
            value={employeeCode}
            onChange={(event) => setEmployeeCode(event.target.value)}
            placeholder="EMP-004"
          />
          <DepartmentField value={departmentId} onChange={setDepartmentId} />
        </div>

        <div className="grid grid-cols-2 gap-4">
          <TextField
            label="Téléphone"
            type="tel"
            value={phone}
            onChange={(event) => setPhone(event.target.value)}
            placeholder="+257 79 000 000"
          />
          <TextField
            label="Email"
            type="email"
            value={email}
            onChange={(event) => setEmail(event.target.value)}
            placeholder="prenom.nom@example.com"
          />
        </div>

        <div className="flex justify-end gap-2 pt-2">
          <Button type="button" variant="outline" onClick={onClose} disabled={submitting}>
            Annuler
          </Button>
          <Button type="submit" loading={submitting}>
            {mode === "create" ? "Ajouter l'employé" : "Enregistrer"}
          </Button>
        </div>
      </form>
    </Modal>
  )
}
