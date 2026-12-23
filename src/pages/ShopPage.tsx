import React, { useState } from 'react';
import { Minus, Plus, ShoppingBag, Star, Store } from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import { SHOP_CATEGORIES } from '../data/seed';
import { Modal } from '../components/ui/Modal';
import type { ShopProduct } from '../types/postgram';

export const ShopPage: React.FC = () => {
  const {
    products,
    cart,
    cartCount,
    orders,
    addToCart,
    updateCartQty,
    checkoutCart,
    createProduct,
  } = usePostgram();

  const [category, setCategory] = useState('All');
  const [selectedProduct, setSelectedProduct] = useState<ShopProduct | null>(null);
  const [showCart, setShowCart] = useState(false);
  const [showCreate, setShowCreate] = useState(false);
  const [showOrders, setShowOrders] = useState(false);

  const [title, setTitle] = useState('');
  const [desc, setDesc] = useState('');
  const [price, setPrice] = useState('29');
  const [cat, setCat] = useState('Digital');
  const [shopType, setShopType] = useState<'digital' | 'physical'>('digital');

  const filtered = products.filter((p) => category === 'All' || p.category === category);

  const cartLines = cart
    .map((item) => {
      const prod = products.find((p) => p.id === item.productId);
      return prod ? { ...item, product: prod } : null;
    })
    .filter(Boolean) as Array<{ productId: string; quantity: number; product: ShopProduct }>;

  const cartTotal = cartLines.reduce((sum, l) => sum + l.product.price * l.quantity, 0);

  const handleCreate = (e: React.FormEvent) => {
    e.preventDefault();
    if (!title.trim()) return;
    createProduct({
      title,
      description: desc,
      category: cat,
      price: Math.max(1, Number(price) || 1),
      shopType,
    });
    setTitle('');
    setDesc('');
    setPrice('29');
    setShowCreate(false);
  };

  return (
    <div className="space-y-5 px-3 py-4 sm:px-0">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold tracking-tight">Creator Shop</h1>
          <p className="text-xs text-[var(--pg-text-muted)]">
            Digital presets, templates, prints, and hardware from Postgram creators
          </p>
        </div>
        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={() => setShowOrders(true)}
            className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-card)] px-3 py-2 text-xs font-semibold hover:bg-[var(--pg-hover)]"
          >
            Orders ({orders.length})
          </button>
          <button
            type="button"
            onClick={() => setShowCreate(true)}
            className="inline-flex items-center gap-1 rounded-xl border border-[var(--pg-border)] bg-[var(--pg-card)] px-3 py-2 text-xs font-semibold hover:bg-[var(--pg-hover)]"
          >
            <Plus className="h-3.5 w-3.5" /> List Item
          </button>
          <button
            type="button"
            onClick={() => setShowCart(true)}
            className="pg-gradient inline-flex items-center gap-1.5 rounded-xl px-4 py-2 text-xs font-semibold text-white"
          >
            <ShoppingBag className="h-4 w-4" />
            <span className="font-mono-num">Cart ({cartCount})</span>
          </button>
        </div>
      </div>

      {/* Category Filter */}
      <div className="pg-scrollbar-hide flex gap-1.5 overflow-x-auto rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface)] p-1">
        {SHOP_CATEGORIES.map((c) => (
          <button
            key={c}
            type="button"
            onClick={() => setCategory(c)}
            className={`shrink-0 rounded-lg px-3.5 py-1.5 text-xs font-semibold whitespace-nowrap ${
              category === c
                ? 'bg-[var(--pg-brand)] text-white'
                : 'text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]'
            }`}
          >
            {c}
          </button>
        ))}
      </div>

      {/* Product Grid */}
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {filtered.map((p) => (
          <div
            key={p.id}
            className="flex flex-col overflow-hidden rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)]"
          >
            <button
              type="button"
              onClick={() => setSelectedProduct(p)}
              className="relative aspect-[4/3] w-full overflow-hidden text-left"
              style={{ background: p.bgGradient }}
            >
              {p.imageUrl && (
                <img
                  src={p.imageUrl}
                  alt={p.title}
                  className="h-full w-full object-cover transition-transform duration-300 hover:scale-105"
                />
              )}
            </button>
            <div className="flex flex-1 flex-col p-4">
              <div className="text-xs text-[var(--pg-text-muted)]">
                {p.shopName} · {p.shopType === 'digital' ? 'Digital' : 'Physical'}
              </div>
              <button
                type="button"
                onClick={() => setSelectedProduct(p)}
                className="mt-1 text-left font-bold leading-snug hover:text-[var(--pg-brand)]"
              >
                {p.title}
              </button>
              <div className="mt-1.5 flex items-center gap-1 text-xs text-[var(--pg-text-secondary)]">
                <Star className="h-3.5 w-3.5 fill-[#F2B94B] text-[#F2B94B]" />
                <span className="font-mono-num font-semibold">{p.rating.toFixed(1)}</span>
                <span className="font-mono-num text-[var(--pg-text-muted)]">({p.ratingCount})</span>
              </div>
              <div className="mt-auto flex items-center justify-between pt-4">
                <span className="font-mono-num text-lg font-extrabold">${p.price}</span>
                <button
                  type="button"
                  onClick={() => addToCart(p.id)}
                  className="rounded-lg bg-[var(--pg-brand)] px-3.5 py-1.5 text-xs font-semibold text-white hover:bg-[var(--pg-brand-hover)]"
                >
                  Add to Cart
                </button>
              </div>
            </div>
          </div>
        ))}
      </div>

      {/* Product Detail Modal */}
      <Modal
        open={Boolean(selectedProduct)}
        onClose={() => setSelectedProduct(null)}
        title={selectedProduct?.title}
        maxWidth="max-w-md"
      >
        {selectedProduct && (
          <div className="space-y-4 p-5">
            <div
              className="aspect-[4/3] overflow-hidden rounded-xl"
              style={{ background: selectedProduct.bgGradient }}
            >
              {selectedProduct.imageUrl && (
                <img
                  src={selectedProduct.imageUrl}
                  alt={selectedProduct.title}
                  className="h-full w-full object-cover"
                />
              )}
            </div>
            <div className="text-xs text-[var(--pg-text-muted)]">
              {selectedProduct.shopName} ({selectedProduct.shopHandle}) · {selectedProduct.category}
            </div>
            <p className="text-sm leading-relaxed text-[var(--pg-text-secondary)]">
              {selectedProduct.description}
            </p>
            <div className="flex items-center justify-between border-t border-[var(--pg-border)] pt-3">
              <span className="font-mono-num text-2xl font-extrabold">${selectedProduct.price}</span>
              <button
                type="button"
                onClick={() => {
                  addToCart(selectedProduct.id);
                  setSelectedProduct(null);
                }}
                className="pg-gradient rounded-xl px-5 py-2.5 text-sm font-semibold text-white"
              >
                Add to Cart
              </button>
            </div>
          </div>
        )}
      </Modal>

      {/* Cart Modal */}
      <Modal open={showCart} onClose={() => setShowCart(false)} title="Your Cart" maxWidth="max-w-md">
        <div className="space-y-4 p-5">
          {cartLines.length === 0 ? (
            <p className="py-6 text-center text-sm text-[var(--pg-text-muted)]">Your cart is empty.</p>
          ) : (
            <>
              <div className="space-y-3">
                {cartLines.map(({ product, quantity }) => (
                  <div
                    key={product.id}
                    className="flex items-center justify-between gap-3 rounded-xl border border-[var(--pg-border)] p-3"
                  >
                    <div className="min-w-0 flex-1">
                      <div className="truncate text-sm font-bold">{product.title}</div>
                      <div className="font-mono-num text-xs text-[var(--pg-text-muted)]">
                        ${product.price} each
                      </div>
                    </div>
                    <div className="flex items-center gap-2">
                      <button
                        type="button"
                        onClick={() => updateCartQty(product.id, -1)}
                        className="flex h-7 w-7 items-center justify-center rounded-lg border border-[var(--pg-border)]"
                      >
                        <Minus className="h-3.5 w-3.5" />
                      </button>
                      <span className="font-mono-num w-5 text-center text-sm font-bold">
                        {quantity}
                      </span>
                      <button
                        type="button"
                        onClick={() => updateCartQty(product.id, 1)}
                        className="flex h-7 w-7 items-center justify-center rounded-lg border border-[var(--pg-border)]"
                      >
                        <Plus className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  </div>
                ))}
              </div>
              <div className="flex items-center justify-between border-t border-[var(--pg-border)] pt-3 text-base font-extrabold">
                <span>Total</span>
                <span className="font-mono-num">${cartTotal.toFixed(2)}</span>
              </div>
              <button
                type="button"
                onClick={() => {
                  checkoutCart();
                  setShowCart(false);
                }}
                className="pg-gradient w-full rounded-xl py-2.5 text-sm font-semibold text-white"
              >
                Place Order (Demo)
              </button>
            </>
          )}
        </div>
      </Modal>

      {/* Orders Modal */}
      <Modal open={showOrders} onClose={() => setShowOrders(false)} title="Order History" maxWidth="max-w-md">
        <div className="space-y-3 p-5">
          {orders.map((ord) => (
            <div key={ord.id} className="rounded-xl border border-[var(--pg-border)] p-3.5">
              <div className="flex items-center justify-between text-sm">
                <span className="font-mono-num font-bold">{ord.id}</span>
                <span className="capitalize text-xs text-[var(--pg-brand)] font-semibold">
                  {ord.status}
                </span>
              </div>
              <p className="mt-1 text-xs text-[var(--pg-text-secondary)]">
                {ord.items.map((i) => `${i.quantity}x ${i.title}`).join(', ')}
              </p>
              <div className="font-mono-num mt-2 text-sm font-bold">${ord.total.toFixed(2)}</div>
            </div>
          ))}
        </div>
      </Modal>

      {/* List New Item Modal */}
      <Modal open={showCreate} onClose={() => setShowCreate(false)} title="List New Product" maxWidth="max-w-md">
        <form onSubmit={handleCreate} className="space-y-3.5 p-5">
          <input
            type="text"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            placeholder="Product title"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <textarea
            value={desc}
            onChange={(e) => setDesc(e.target.value)}
            rows={2}
            placeholder="Description"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <div className="grid grid-cols-3 gap-2.5">
            <input
              type="number"
              min="1"
              value={price}
              onChange={(e) => setPrice(e.target.value)}
              placeholder="Price ($)"
              className="font-mono-num rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2 text-sm"
            />
            <select
              value={cat}
              onChange={(e) => setCat(e.target.value)}
              className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-2.5 py-2 text-sm"
            >
              {SHOP_CATEGORIES.filter((c) => c !== 'All').map((c) => (
                <option key={c}>{c}</option>
              ))}
            </select>
            <select
              value={shopType}
              onChange={(e) => setShopType(e.target.value as 'digital' | 'physical')}
              className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-2.5 py-2 text-sm"
            >
              <option value="digital">Digital</option>
              <option value="physical">Physical</option>
            </select>
          </div>
          <button
            type="submit"
            disabled={!title.trim()}
            className="pg-gradient w-full rounded-xl py-2.5 text-sm font-semibold text-white disabled:opacity-45"
          >
            Publish Listing
          </button>
        </form>
      </Modal>
    </div>
  );
};

export const MarketPage: React.FC = () => {
  const { products, addToCart, navigate } = usePostgram();
  return (
    <div className="space-y-5 px-3 py-4 sm:px-0">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold tracking-tight">Market</h1>
          <p className="text-xs text-[var(--pg-text-muted)]">
            Featured drops and trending creator goods
          </p>
        </div>
        <button
          type="button"
          onClick={() => navigate('shop')}
          className="inline-flex items-center gap-1.5 rounded-xl bg-[var(--pg-brand)] px-4 py-2 text-xs font-semibold text-white"
        >
          <Store className="h-4 w-4" /> Browse All Shops
        </button>
      </div>

      <div className="grid gap-4 sm:grid-cols-2">
        {products.map((item) => (
          <div
            key={item.id}
            className="flex gap-4 rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-3.5"
          >
            <div
              className="h-28 w-28 shrink-0 overflow-hidden rounded-xl"
              style={{ background: item.bgGradient }}
            >
              {item.imageUrl && (
                <img src={item.imageUrl} alt={item.title} className="h-full w-full object-cover" />
              )}
            </div>
            <div className="flex min-w-0 flex-1 flex-col justify-between">
              <div>
                <div className="text-xs text-[var(--pg-text-muted)]">{item.shopName}</div>
                <div className="truncate font-bold">{item.title}</div>
                <p className="mt-0.5 line-clamp-2 text-xs text-[var(--pg-text-secondary)]">
                  {item.description}
                </p>
              </div>
              <div className="flex items-center justify-between pt-2">
                <span className="font-mono-num text-base font-extrabold">${item.price}</span>
                <button
                  type="button"
                  onClick={() => addToCart(item.id)}
                  className="rounded-lg bg-[var(--pg-brand-soft)] px-3 py-1 text-xs font-semibold text-[var(--pg-brand)] dark:text-[var(--pg-brand-accent)]"
                >
                  Add
                </button>
              </div>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
};
