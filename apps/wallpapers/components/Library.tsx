"use client";
import { useCallback, useEffect, useRef, useState, type PointerEvent } from "react";
import type { Heart } from "@/lib/hearts";
import { ChevronLeft, ChevronRight, CloseIcon, DownloadIcon, ExternalIcon, HeartIcon } from "./Icons";
import styles from "./Library.module.css";

/** The picker: a grid of hearted wallpapers; tap one to page through them full screen. */
export function Library({ hearts: list }: { hearts: Heart[] | null }) {
  const loading = list === null;
  const hearts = list ?? [];
  const [open, setOpen] = useState<number | null>(null);

  // The viewer is a history entry, so a phone's Back gesture closes it.
  const show = (i: number) => {
    history.pushState({ viewer: true }, "");
    setOpen(i);
  };
  const close = useCallback(() => {
    if (history.state?.viewer) history.back();
    else setOpen(null);
  }, []);
  useEffect(() => {
    const onPop = () => setOpen(null);
    window.addEventListener("popstate", onPop);
    return () => window.removeEventListener("popstate", onPop);
  }, []);

  const step = useCallback(
    (d: number) => setOpen((i) => (i === null ? i : (i + d + hearts.length) % hearts.length)),
    [hearts.length],
  );

  return (
    <main className={styles.page}>
      <header className={styles.header}>
        <p className={styles.eyebrow}><HeartIcon size={16} filled /> From wallhaven</p>
        <h1>Hearts</h1>
        <p className={styles.sub}>
          {loading ? "Loading…" : hearts.length === 0 ? "Nothing hearted yet." : `${hearts.length} wallpapers, synced from x00.`}
        </p>
      </header>

      <ul className={styles.grid} aria-busy={loading}>
        {loading && Array.from({ length: 8 }, (_, i) => <li key={i} className={styles.skeleton} aria-hidden />)}
        {hearts.map((h, i) => (
          <li key={h.id}>
            <button className={styles.tile} onClick={() => show(i)} aria-label={`Open wallpaper ${i + 1} of ${hearts.length}`}
              style={{ background: h.colors[0] ?? "var(--fill)" }}>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={h.thumb_url} alt="" loading={i < 8 ? "eager" : "lazy"} decoding="async" />
              {h.width && <span className={styles.res}>{h.width}×{h.height}</span>}
            </button>
          </li>
        ))}
      </ul>

      {open !== null && <Viewer hearts={hearts} index={open} onClose={close} onStep={step} />}
    </main>
  );
}

type ViewerProps = { hearts: Heart[]; index: number; onClose: () => void; onStep: (d: number) => void };

/**
 * Full screen, made for thumbs: swipe sideways for the next one, swipe down
 * to close, tap to hide the controls. Fit shows the whole wallpaper; Fill
 * covers the screen (handy for wide wallpapers on a tall phone).
 */
function Viewer({ hearts, index, onClose, onStep }: ViewerProps) {
  const heart = hearts[index];
  const [fill, setFill] = useState(false);
  const [chrome, setChrome] = useState(true);
  const [loaded, setLoaded] = useState<string | null>(null);
  const [drag, setDrag] = useState({ x: 0, y: 0 });
  const start = useRef<{ x: number; y: number; t: number; axis: "x" | "y" | null } | null>(null);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") onClose();
      if (e.key === "ArrowRight") onStep(1);
      if (e.key === "ArrowLeft") onStep(-1);
    };
    document.addEventListener("keydown", onKey);
    document.body.style.overflow = "hidden";
    return () => { document.removeEventListener("keydown", onKey); document.body.style.overflow = ""; };
  }, [onClose, onStep]);

  // Fetch the neighbours' full images ahead, so swiping doesn't wait.
  useEffect(() => {
    for (const d of [1, -1]) {
      const n = hearts[(index + d + hearts.length) % hearts.length];
      const img = new Image();
      img.decoding = "async";
      img.src = n.image_url;
    }
  }, [hearts, index]);

  const down = (e: PointerEvent<HTMLDivElement>) => {
    if (e.pointerType === "mouse" && e.button !== 0) return;
    start.current = { x: e.clientX, y: e.clientY, t: performance.now(), axis: null };
  };
  const move = (e: PointerEvent<HTMLDivElement>) => {
    const s = start.current;
    if (!s) return;
    const dx = e.clientX - s.x, dy = e.clientY - s.y;
    if (!s.axis && Math.hypot(dx, dy) > 10) {
      s.axis = Math.abs(dx) > Math.abs(dy) ? "x" : "y";
      e.currentTarget.setPointerCapture(e.pointerId);
    }
    if (s.axis === "x") setDrag({ x: dx, y: 0 });
    if (s.axis === "y" && dy > 0) setDrag({ x: 0, y: dy });
  };
  const up = (e: PointerEvent<HTMLDivElement>) => {
    const s = start.current;
    start.current = null;
    if (!s) return;
    const dx = e.clientX - s.x, dy = e.clientY - s.y;
    const fast = performance.now() - s.t < 250;
    setDrag({ x: 0, y: 0 });
    if (!s.axis) { setChrome((c) => !c); return; } // a tap
    if (s.axis === "x" && (Math.abs(dx) > 60 || (fast && Math.abs(dx) > 20))) onStep(dx < 0 ? 1 : -1);
    if (s.axis === "y" && (dy > 110 || (fast && dy > 40))) onClose();
  };
  const cancel = () => { start.current = null; setDrag({ x: 0, y: 0 }); };

  const dragging = drag.x !== 0 || drag.y !== 0;
  const fade = Math.max(0.4, 1 - drag.y / 400);

  return (
    <div className={`${styles.viewer} ${chrome ? "" : styles.bare}`} role="dialog" aria-modal="true"
      aria-label={`Wallpaper ${index + 1} of ${hearts.length}`} style={{ backgroundColor: `rgba(0,0,0,${fade})` }}>
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img className={styles.blurred} src={heart.thumb_url} alt="" aria-hidden style={{ opacity: fade }} />

      <div className={styles.stage} onPointerDown={down} onPointerMove={move} onPointerUp={up} onPointerCancel={cancel}
        style={{
          transform: `translate(${drag.x}px, ${drag.y}px) scale(${1 - drag.y / 1600})`,
          transition: dragging ? "none" : undefined,
        }}>
        {/* The thumbnail shows at once; the full image fades in over it. */}
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img className={`${styles.full} ${fill ? styles.fill : ""}`} src={heart.thumb_url} alt="" aria-hidden draggable={false} />
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img key={heart.id}
          className={`${styles.full} ${fill ? styles.fill : ""} ${loaded === heart.id ? styles.ready : styles.loading}`}
          src={heart.image_url} alt={`Wallpaper ${heart.id}, ${heart.width}×${heart.height}`} draggable={false}
          decoding="async" onLoad={() => setLoaded(heart.id)} />
      </div>

      <div className={styles.topbar}>
        <button className={`${styles.icon} glass-clear`} onClick={onClose} aria-label="Close"><CloseIcon size={20} /></button>
        <span className={`${styles.meta} glass-clear`} aria-live="polite">
          {index + 1} of {hearts.length}
          <span className={styles.dim}> · {heart.width}×{heart.height}</span>
        </span>
        <button className={`${styles.pill} glass-clear`} onClick={() => setFill((f) => !f)} aria-pressed={fill}>
          {fill ? "Fit" : "Fill"}
        </button>
      </div>

      <button className={`${styles.icon} ${styles.prev} glass-clear`} onClick={() => onStep(-1)} aria-label="Previous wallpaper"><ChevronLeft size={22} /></button>
      <button className={`${styles.icon} ${styles.next} glass-clear`} onClick={() => onStep(1)} aria-label="Next wallpaper"><ChevronRight size={22} /></button>

      <div className={`${styles.toolbar} glass-clear`}>
        <a className={styles.primary} href={heart.page_url} target="_blank" rel="noreferrer">
          <ExternalIcon size={18} /> Open on wallhaven
        </a>
        <a className={styles.icon} href={heart.image_url} target="_blank" rel="noreferrer" aria-label="Open full-size image">
          <DownloadIcon size={20} />
        </a>
      </div>
    </div>
  );
}
