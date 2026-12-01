import { useState } from "react"

function readIds(storageKey: string): Set<string> {
  try {
    const raw = localStorage.getItem(storageKey)
    const parsed: unknown = raw ? JSON.parse(raw) : []
    return new Set(Array.isArray(parsed) ? parsed.filter((id): id is string => typeof id === "string") : [])
  } catch {
    return new Set()
  }
}

function writeIds(storageKey: string, ids: Set<string>) {
  try {
    localStorage.setItem(storageKey, JSON.stringify([...ids]))
  } catch {
    // Stockage indisponible (navigation privée, quota…) : l'état reste en mémoire.
  }
}

/**
 * Sections repliées d'une page, mémorisées dans ce navigateur : on retrouve
 * la page telle qu'on l'a laissée.
 */
export function useCollapsedSections(storageKey: string) {
  const [collapsedIds, setCollapsedIds] = useState<Set<string>>(() => readIds(storageKey))

  const update = (next: Set<string>) => {
    setCollapsedIds(next)
    writeIds(storageKey, next)
  }

  const isCollapsed = (id: string) => collapsedIds.has(id)

  const toggle = (id: string) => {
    const next = new Set(collapsedIds)
    if (next.has(id)) next.delete(id)
    else next.add(id)
    update(next)
  }

  /** Replie d'un coup les sections données (les autres ne bougent pas). */
  const collapse = (ids: Iterable<string>) => update(new Set([...collapsedIds, ...ids]))

  /** Déplie tout. */
  const expandAll = () => update(new Set())

  return { isCollapsed, toggle, collapse, expandAll }
}
