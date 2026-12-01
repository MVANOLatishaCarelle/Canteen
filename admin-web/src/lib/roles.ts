import type { UserRole } from "../api/types"

export const ROLE_LABELS: Record<UserRole, string> = {
  EMPLOYEE: "Employé",
  MEAL_MANAGER: "Gestionnaire de repas",
  ADMIN: "Administrateur",
}

export const ROLE_LABELS_PLURAL: Record<UserRole, string> = {
  EMPLOYEE: "Employés",
  MEAL_MANAGER: "Gestionnaires de repas",
  ADMIN: "Administrateurs",
}

/** Classes Tailwind pour un badge de rôle — un ton par rôle, cohérent partout. */
export const ROLE_BADGE_CLASSES: Record<UserRole, string> = {
  EMPLOYEE: "bg-ink-100 text-ink-700 ring-ink-200",
  MEAL_MANAGER: "bg-leaf-100 text-leaf-700 ring-leaf-200",
  ADMIN: "bg-ember-100 text-ember-700 ring-ember-200",
}

/** "Nouvel employé", "Nouveau gestionnaire de repas", "Nouvel administrateur" — l'élision
 * devant voyelle ne se déduit pas d'un simple gabarit "Nouveau {rôle}". */
export const NEW_ACCOUNT_LABEL: Record<UserRole, string> = {
  EMPLOYEE: "Nouvel employé",
  MEAL_MANAGER: "Nouveau gestionnaire de repas",
  ADMIN: "Nouvel administrateur",
}

/** Complète "… a été créé {phrase}." avec la bonne élision selon le rôle. */
export const CREATED_AS_PHRASE: Record<UserRole, string> = {
  EMPLOYEE: "en tant qu'employé",
  MEAL_MANAGER: "en tant que gestionnaire de repas",
  ADMIN: "en tant qu'administrateur",
}
