"use client";
import { useSyncExternalStore } from "react";

// Values that live outside React (localStorage, the URL), read without the
// set-state-in-an-effect dance: the server renders `server`, the browser the
// real value, and React reconciles the two after hydration.
const EVENT = "hearts-store";
const subscribe = (fn: () => void) => {
  window.addEventListener("storage", fn);
  window.addEventListener(EVENT, fn);
  return () => { window.removeEventListener("storage", fn); window.removeEventListener(EVENT, fn); };
};

export function useStored(key: string): string | null | undefined {
  return useSyncExternalStore(subscribe, () => localStorage.getItem(key), () => undefined);
}
export function store(key: string, value: string) {
  localStorage.setItem(key, value);
  window.dispatchEvent(new Event(EVENT));
}
export function useQuery(name: string): string | null {
  return useSyncExternalStore(subscribe, () => new URLSearchParams(location.search).get(name), () => null);
}
