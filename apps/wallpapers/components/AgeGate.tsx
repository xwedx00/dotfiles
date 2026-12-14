"use client";
import type { ReactNode } from "react";
import { store, useStored } from "@/lib/client-store";
import { HeartIcon } from "./Icons";
import styles from "./AgeGate.module.css";

const KEY = "hearts-18-confirmed";

/**
 * Every wallpaper here is rated sketchy or NSFW on wallhaven, so nothing
 * (no image request at all) happens until the visitor says they're 18+.
 * The answer is kept in this browser only.
 */
export function AgeGate({ children }: { children: ReactNode }) {
  const answer = useStored(KEY); // undefined while rendering on the server

  if (answer === "1") return <>{children}</>;
  if (answer === undefined) return <div className={styles.blank} />;
  return (
    <main className={styles.gate}>
      <div className={styles.card} role="dialog" aria-modal="true" aria-labelledby="gate-title">
        <span className={styles.badge}><HeartIcon size={30} filled /></span>
        <h1 id="gate-title">Adult wallpapers</h1>
        <p>This collection includes wallpapers rated sketchy and NSFW on wallhaven. Continue only if you&rsquo;re 18 or older.</p>
        <button className={styles.primary} onClick={() => store(KEY, "1")}>
          I&rsquo;m 18 or Older
        </button>
        <a className={styles.secondary} href="https://wallhaven.cc">Leave</a>
      </div>
    </main>
  );
}
