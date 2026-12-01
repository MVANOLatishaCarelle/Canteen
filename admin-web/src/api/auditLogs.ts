import { api } from "./client"
import type { AuditLogEntry } from "./types"

export interface ListAuditLogsParams {
  actor_id?: string
  action?: string
  entity_type?: string
  search?: string
  date_from?: string
  date_to?: string
  skip?: number
  limit?: number
}

export async function listAuditLogs(params: ListAuditLogsParams = {}): Promise<AuditLogEntry[]> {
  const { data } = await api.get<AuditLogEntry[]>("/audit-logs", { params })

  return data
}
