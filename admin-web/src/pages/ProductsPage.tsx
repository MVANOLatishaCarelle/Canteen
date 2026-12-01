import { useEffect, useMemo, useState } from "react"
import {
  AlertTriangle,
  ChevronDown,
  ChevronsDownUp,
  ChevronsUpDown,
  Eye,
  EyeOff,
  FolderPlus,
  Pencil,
  Plus,
  RefreshCw,
  Search,
  Soup,
  Trash2,
  UtensilsCrossed,
} from "lucide-react"
import { AdminLayout } from "../components/layout/AdminLayout"
import { Card } from "../components/ui/Card"
import { Button } from "../components/ui/Button"
import { Badge } from "../components/ui/Badge"
import { EmptyState, PageSpinner } from "../components/ui/States"
import { ConfirmDialog } from "../components/ui/ConfirmDialog"
import { CategoryFormModal } from "../components/products/CategoryFormModal"
import { ProductFormModal } from "../components/products/ProductFormModal"
import { LunchPriceModal } from "../components/products/LunchPriceModal"
import { useAuth } from "../context/AuthContext"
import { useToast } from "../context/ToastContext"
import { listProductCategories, deleteProductCategory } from "../api/productCategories"
import { listProducts, setProductAvailability, deleteProduct } from "../api/products"
import { getLunchPrice } from "../api/settings"
import { extractErrorMessage } from "../api/client"
import { formatAmount } from "../lib/format"
import { BUDGET_CATEGORY_BADGE_CLASSES, BUDGET_CATEGORY_LABELS } from "../lib/budgetCategories"
import { useCollapsedSections } from "../lib/useCollapsedSections"
import type { Product, ProductCategory } from "../api/types"

export function ProductsPage() {
  const { user } = useAuth()
  const isAdmin = user?.role === "ADMIN"
  const toast = useToast()

  const [categories, setCategories] = useState<ProductCategory[]>([])
  const [products, setProducts] = useState<Product[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [search, setSearch] = useState("")
  // Prix unique du déjeuner : `undefined` tant qu'il n'a pas pu être chargé.
  const [lunchPrice, setLunchPrice] = useState<number | null | undefined>(undefined)
  const [editingLunchPrice, setEditingLunchPrice] = useState(false)
  const collapsedCategories = useCollapsedSections("products.collapsedCategories")

  const [categoryForm, setCategoryForm] = useState<{ mode: "create" | "edit"; category?: ProductCategory } | null>(
    null,
  )
  const [categoryToDelete, setCategoryToDelete] = useState<ProductCategory | null>(null)
  const [deletingCategory, setDeletingCategory] = useState(false)

  const [productForm, setProductForm] = useState<{
    mode: "create" | "edit"
    product?: Product
    defaultCategoryId?: string
  } | null>(null)
  const [productToDelete, setProductToDelete] = useState<Product | null>(null)
  const [deletingProduct, setDeletingProduct] = useState(false)

  const load = () => {
    setLoading(true)
    setError(null)

    // Le prix du déjeuner est chargé à part : s'il échoue, le catalogue s'affiche quand même.
    getLunchPrice()
      .then(({ lunch_price }) => setLunchPrice(lunch_price))
      .catch(() => setLunchPrice(undefined))

    Promise.all([listProductCategories(), listProducts({ limit: 200 })])
      .then(([categoryList, productList]) => {
        setCategories(categoryList)
        setProducts(productList)
      })
      .catch((err) => setError(extractErrorMessage(err, "Impossible de charger le catalogue.")))
      .finally(() => setLoading(false))
  }

  useEffect(load, [])

  const normalizedSearch = search.trim().toLowerCase()

  const productsByCategory = useMemo(() => {
    const map = new Map<string, Product[]>()

    for (const product of products) {
      if (normalizedSearch && !product.name.toLowerCase().includes(normalizedSearch)) continue

      const list = map.get(product.category.id) ?? []
      list.push(product)
      map.set(product.category.id, list)
    }

    return map
  }, [products, normalizedSearch])

  const visibleCategories = normalizedSearch
    ? categories.filter((category) => (productsByCategory.get(category.id)?.length ?? 0) > 0)
    : categories

  // Pendant une recherche, tout est déplié pour que les résultats restent visibles.
  const isCollapsed = (categoryId: string) => !normalizedSearch && collapsedCategories.isCollapsed(categoryId)
  const allCollapsed =
    categories.length > 0 && categories.every((category) => collapsedCategories.isCollapsed(category.id))

  const toggleCategory = (categoryId: string) => collapsedCategories.toggle(categoryId)

  const toggleAll = () => {
    if (allCollapsed) collapsedCategories.expandAll()
    else collapsedCategories.collapse(categories.map((category) => category.id))
  }

  const handleToggleAvailability = async (product: Product) => {
    try {
      await setProductAvailability(product.id, !product.is_available)
      toast.success(
        product.is_available ? `« ${product.name} » est maintenant indisponible.` : `« ${product.name} » est de nouveau disponible.`,
      )
      load()
    } catch (err) {
      toast.error(extractErrorMessage(err, "Action impossible."))
    }
  }

  const handleDeleteCategory = async () => {
    if (!categoryToDelete) return
    setDeletingCategory(true)

    try {
      await deleteProductCategory(categoryToDelete.id)
      toast.success(`Catégorie « ${categoryToDelete.name} » supprimée.`)
      setCategoryToDelete(null)
      load()
    } catch (err) {
      toast.error(extractErrorMessage(err, "Impossible de supprimer cette catégorie."))
    } finally {
      setDeletingCategory(false)
    }
  }

  const handleDeleteProduct = async () => {
    if (!productToDelete) return
    setDeletingProduct(true)

    try {
      await deleteProduct(productToDelete.id)
      toast.success(`« ${productToDelete.name} » a été supprimé.`)
      setProductToDelete(null)
      load()
    } catch (err) {
      toast.error(extractErrorMessage(err, "Impossible de supprimer ce produit."))
    } finally {
      setDeletingProduct(false)
    }
  }

  return (
    <AdminLayout
      title="Produits"
      description="Catégories, produits et prix composant le catalogue du réfectoire."
    >
      <div className="space-y-5">
        <Card>
          <div className="flex flex-col gap-4 border-b border-ink-100 px-6 py-5 sm:flex-row sm:items-center sm:justify-between">
            <div className="relative flex-1 sm:max-w-xs">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-ink-400" />
              <input
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Rechercher un produit…"
                className="h-9 w-full rounded-lg border border-ink-200 bg-white pl-9 pr-3 text-sm text-ink-900 placeholder:text-ink-400 focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
              />
            </div>
            <div className="flex flex-wrap items-center gap-2">
              {categories.length > 0 && (
                <Button
                  variant="outline"
                  onClick={toggleAll}
                  disabled={!!normalizedSearch}
                  title={normalizedSearch ? "Indisponible pendant une recherche" : undefined}
                >
                  {allCollapsed ? <ChevronsUpDown className="h-4 w-4" /> : <ChevronsDownUp className="h-4 w-4" />}
                  {allCollapsed ? "Tout déplier" : "Tout réduire"}
                </Button>
              )}
              {isAdmin && (
                <Button variant="outline" onClick={() => setCategoryForm({ mode: "create" })}>
                  <FolderPlus className="h-4 w-4" />
                  Nouvelle catégorie
                </Button>
              )}
            </div>
          </div>
        </Card>

        <Card>
          <div className="flex flex-col gap-3 px-6 py-4 sm:flex-row sm:items-center sm:justify-between">
            <div className="flex items-start gap-3">
              <span className="mt-0.5 flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-leaf-50 text-leaf-700">
                <Soup className="h-5 w-5" />
              </span>
              <div>
                <p className="text-sm font-semibold text-ink-900">
                  Prix du déjeuner :{" "}
                  {lunchPrice === undefined ? (
                    <span className="font-normal text-ink-400">indisponible</span>
                  ) : lunchPrice === null ? (
                    <span className="text-ember-700">non défini</span>
                  ) : (
                    formatAmount(lunchPrice)
                  )}
                </p>
                <p className="text-sm text-ink-500">
                  {lunchPrice === null
                    ? "Tant qu'il n'est pas défini, aucun déjeuner ne peut être enregistré au comptoir."
                    : "Un prix unique pour tout le menu du jour : les produits du déjeuner n'ont pas de prix propre."}
                </p>
              </div>
            </div>
            {isAdmin && lunchPrice !== undefined && (
              <Button
                variant={lunchPrice === null ? "primary" : "outline"}
                size="sm"
                onClick={() => setEditingLunchPrice(true)}
              >
                <Pencil className="h-4 w-4" />
                {lunchPrice === null ? "Définir le prix" : "Modifier"}
              </Button>
            )}
          </div>
        </Card>

        {loading ? (
          <Card>
            <PageSpinner />
          </Card>
        ) : error ? (
          <Card>
            <div className="flex flex-col items-center gap-3 px-6 py-14 text-center">
              <AlertTriangle className="h-8 w-8 text-red-500" />
              <p className="font-semibold text-ink-700">{error}</p>
              <Button variant="outline" size="sm" onClick={load}>
                <RefreshCw className="h-4 w-4" />
                Réessayer
              </Button>
            </div>
          </Card>
        ) : categories.length === 0 ? (
          <Card>
            <EmptyState
              icon={<UtensilsCrossed className="h-6 w-6" />}
              title="Aucune catégorie pour l'instant"
              description={isAdmin ? "Créez une première catégorie pour commencer." : "Aucune catégorie n'a encore été créée."}
              action={
                isAdmin && (
                  <Button size="sm" onClick={() => setCategoryForm({ mode: "create" })}>
                    <Plus className="h-4 w-4" />
                    Nouvelle catégorie
                  </Button>
                )
              }
            />
          </Card>
        ) : visibleCategories.length === 0 ? (
          <Card>
            <EmptyState icon={<Search className="h-6 w-6" />} title="Aucun produit ne correspond à la recherche" />
          </Card>
        ) : (
          visibleCategories.map((category) => {
            const categoryProducts = productsByCategory.get(category.id) ?? []
            const collapsed = isCollapsed(category.id)

            return (
              <Card key={category.id}>
                <div
                  className={`flex items-center justify-between gap-4 px-6 py-4 ${collapsed ? "" : "border-b border-ink-100"}`}
                >
                  <button
                    type="button"
                    onClick={() => toggleCategory(category.id)}
                    disabled={!!normalizedSearch}
                    aria-expanded={!collapsed}
                    aria-controls={`category-products-${category.id}`}
                    title={collapsed ? "Déplier la liste" : "Réduire la liste"}
                    className="-ml-2 flex min-w-0 items-center gap-2 rounded-lg px-2 py-1 text-left transition-colors hover:bg-ink-50 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink-300 disabled:cursor-default disabled:hover:bg-transparent"
                  >
                    <ChevronDown
                      className={`h-4 w-4 shrink-0 text-ink-400 transition-transform duration-150 ${collapsed ? "-rotate-90" : ""}`}
                    />
                    <h3 className="truncate font-semibold text-ink-900">{category.name}</h3>
                    <span className="shrink-0 text-xs text-ink-400">
                      {categoryProducts.length} produit{categoryProducts.length > 1 ? "s" : ""}
                    </span>
                  </button>
                  <div className="flex items-center gap-1.5">
                    {isAdmin && (
                      <Button
                        variant="ghost"
                        size="sm"
                        onClick={() => setProductForm({ mode: "create", defaultCategoryId: category.id })}
                      >
                        <Plus className="h-4 w-4" />
                        Produit
                      </Button>
                    )}
                    {isAdmin && (
                      <Button
                        variant="ghost"
                        size="sm"
                        onClick={() => setCategoryForm({ mode: "edit", category })}
                        title="Renommer"
                      >
                        <Pencil className="h-4 w-4" />
                      </Button>
                    )}
                    {isAdmin && (
                      <Button
                        variant="ghost"
                        size="sm"
                        className="hover:bg-red-50 hover:text-red-600"
                        onClick={() => setCategoryToDelete(category)}
                        title="Supprimer la catégorie"
                      >
                        <Trash2 className="h-4 w-4" />
                      </Button>
                    )}
                  </div>
                </div>

                {collapsed ? null : categoryProducts.length === 0 ? (
                  <p id={`category-products-${category.id}`} className="px-6 py-6 text-sm text-ink-400">
                    Aucun produit dans cette catégorie.
                  </p>
                ) : (
                  <table id={`category-products-${category.id}`} className="w-full text-sm">
                    <tbody>
                      {categoryProducts.map((product) => (
                        <tr key={product.id} className="border-b border-ink-50 last:border-0 hover:bg-ink-50/60">
                          <td className="px-6 py-3 w-full">
                            <p className="font-medium text-ink-900">{product.name}</p>
                            {product.description && (
                              <p className="text-xs text-ink-400">{product.description}</p>
                            )}
                          </td>
                          <td className="whitespace-nowrap px-3 py-3">
                            <Badge className={BUDGET_CATEGORY_BADGE_CLASSES[product.budget_category]}>
                              {BUDGET_CATEGORY_LABELS[product.budget_category]}
                            </Badge>
                          </td>
                          <td className="whitespace-nowrap px-3 py-3 text-right font-semibold text-ink-900">
                            {product.price === null ? (
                              <span className="text-xs font-medium text-ink-400" title="Inclus dans le prix du déjeuner">
                                Inclus au déjeuner
                              </span>
                            ) : (
                              formatAmount(product.price)
                            )}
                          </td>
                          <td className="whitespace-nowrap px-3 py-3">
                            <button
                              onClick={() => handleToggleAvailability(product)}
                              title={product.is_available ? "Marquer indisponible" : "Marquer disponible"}
                              className={`inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-xs font-semibold ring-1 ring-inset transition-colors ${
                                product.is_available
                                  ? "bg-leaf-50 text-leaf-700 ring-leaf-200 hover:bg-leaf-100"
                                  : "bg-ink-100 text-ink-500 ring-ink-200 hover:bg-ink-200"
                              }`}
                            >
                              {product.is_available ? <Eye className="h-3.5 w-3.5" /> : <EyeOff className="h-3.5 w-3.5" />}
                              {product.is_available ? "Disponible" : "Indisponible"}
                            </button>
                          </td>
                          {isAdmin && (
                            <td className="whitespace-nowrap px-3 py-3">
                              <div className="flex justify-end gap-1">
                                <Button
                                  variant="ghost"
                                  size="sm"
                                  onClick={() => setProductForm({ mode: "edit", product })}
                                  title="Modifier"
                                >
                                  <Pencil className="h-4 w-4" />
                                </Button>
                                <Button
                                  variant="ghost"
                                  size="sm"
                                  className="hover:bg-red-50 hover:text-red-600"
                                  onClick={() => setProductToDelete(product)}
                                  title="Supprimer"
                                >
                                  <Trash2 className="h-4 w-4" />
                                </Button>
                              </div>
                            </td>
                          )}
                        </tr>
                      ))}
                    </tbody>
                  </table>
                )}
              </Card>
            )
          })
        )}
      </div>

      {categoryForm && (
        <CategoryFormModal
          mode={categoryForm.mode}
          category={categoryForm.category}
          onClose={() => setCategoryForm(null)}
          onSaved={(message) => {
            toast.success(message)
            setCategoryForm(null)
            load()
          }}
          onError={(message) => toast.error(message)}
        />
      )}

      {productForm && (
        <ProductFormModal
          mode={productForm.mode}
          product={productForm.product}
          categories={categories}
          defaultCategoryId={productForm.defaultCategoryId}
          lunchPrice={lunchPrice ?? null}
          onClose={() => setProductForm(null)}
          onSaved={(message) => {
            toast.success(message)
            setProductForm(null)
            load()
          }}
          onError={(message) => toast.error(message)}
        />
      )}

      {editingLunchPrice && lunchPrice !== undefined && (
        <LunchPriceModal
          currentPrice={lunchPrice}
          onClose={() => setEditingLunchPrice(false)}
          onSaved={(price, message) => {
            toast.success(message)
            setLunchPrice(price)
            setEditingLunchPrice(false)
          }}
          onError={(message) => toast.error(message)}
        />
      )}

      <ConfirmDialog
        open={categoryToDelete !== null}
        title="Supprimer cette catégorie ?"
        description={`« ${categoryToDelete?.name} » ne peut être supprimée que si elle ne contient plus aucun produit.`}
        confirmLabel="Supprimer"
        loading={deletingCategory}
        onConfirm={handleDeleteCategory}
        onCancel={() => setCategoryToDelete(null)}
      />

      <ConfirmDialog
        open={productToDelete !== null}
        title="Supprimer ce produit ?"
        description={`« ${productToDelete?.name} » sera définitivement retiré du catalogue.`}
        confirmLabel="Supprimer"
        loading={deletingProduct}
        onConfirm={handleDeleteProduct}
        onCancel={() => setProductToDelete(null)}
      />
    </AdminLayout>
  )
}
