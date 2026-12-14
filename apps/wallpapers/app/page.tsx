import { Library } from "@/components/Library";
import { getHearts } from "@/lib/hearts";

// The 18+ notice (AgeGate in the layout) keeps this page out of the first
// render on purpose, so nothing loads before consent; Next.js can't check it
// for instant navigation, and doesn't need to.
export const instant = false;

export default async function Home() {
  return <Library hearts={await getHearts()} />;
}
