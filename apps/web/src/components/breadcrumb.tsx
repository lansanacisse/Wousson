import Link from 'next/link';

import { JsonLd, breadcrumbNode } from '@/components/json-ld';

/**
 * Fil d’Ariane des pages de détail, affiché et décrit aux moteurs.
 *
 * HORS DE `ui.tsx`, que des composants clients importent : les données
 * structurées tirent tout le contenu du site, qui partirait au navigateur.
 */
export function Breadcrumb({
  label,
  items,
}: {
  /** Le nom du fil, pour un lecteur d’écran, dans la langue de la page. */
  label: string;
  items: readonly { href: string; label: string }[];
}) {
  return (
    <nav aria-label={label} className="text-sm text-blue-primary/80">
      <JsonLd nodes={[breadcrumbNode(items)]} />
      <ol className="flex flex-wrap items-center gap-2">
        {items.map((item, index) => (
          <li key={item.href} className="flex items-center gap-2">
            {index > 0 ? (
              <span aria-hidden="true" className="text-blue-light">
                /
              </span>
            ) : null}
            <Link
              href={item.href}
              className="link-trace hover:text-blue-primary"
            >
              {item.label}
            </Link>
          </li>
        ))}
      </ol>
    </nav>
  );
}
