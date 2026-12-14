import { Suspense } from "react";
import { Library } from "@/components/Library";
import { getHearts } from "@/lib/hearts";

// Fresh from Neon on every visit.
export const dynamic = "force-dynamic";

export default function Home() {
  return (
    <Suspense fallback={<Library hearts={null} />}>
      <Hearts />
    </Suspense>
  );
}

// Read at request time (Neon), streamed in after the page shell.
async function Hearts() {
  return <Library hearts={await getHearts()} />;
}
