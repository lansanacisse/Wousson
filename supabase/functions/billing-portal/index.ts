// Le portail ou le responsable gere son abonnement (ADR-038) : carte,
// factures, resiliation en fin de periode, changement de formule.
//
// AVEC `payment_id`, elle rend la facture de ce reglement. Le reglement se
// lit avec le jeton de l'appelant : RLS ne rend que ceux de son
// organisation, et au seul responsable.
//
// ELLE APPELLE LA BASE AVEC LE JETON DE L'APPELANT. `billing_portal_target`
// exige le role responsable et ne rend que le client de son organisation :
// personne n'ouvre le portail d'un voisin.

import { APP_ORIGIN, cors } from '../_shared/origins.ts';
import { asCaller, missingCore } from '../_shared/service.ts';
import { providerFor } from '../_shared/payments/registry.ts';

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

Deno.serve(async (request) => {
  const enTetes = cors(request);

  function json(body: unknown, status = 200): Response {
    return new Response(JSON.stringify(body), {
      status,
      headers: { ...enTetes, 'Content-Type': 'application/json' },
    });
  }

  const fail = (code: string, error: string, status: number) =>
    json({ code, error }, status);

  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: enTetes });
  }

  if (request.method !== 'POST') {
    return fail('invalid_request', 'Méthode non prise en charge.', 405);
  }

  const absentes = missingCore();
  if (absentes.length > 0) {
    console.error(`Variables manquantes : ${absentes.join(', ')}`);
    return fail('misconfigured', 'Le service n’est pas configuré.', 503);
  }

  const authorization = request.headers.get('Authorization');
  if (!authorization) {
    return fail('unauthorized', 'Session requise.', 401);
  }

  const client = asCaller(authorization);

  const corps = (await request.json().catch(() => null)) as
    | { payment_id?: unknown }
    | null;
  if (corps?.payment_id !== undefined) {
    const id = corps.payment_id;
    if (typeof id !== 'string' || !UUID.test(id)) {
      return fail('invalid_request', 'Règlement inconnu.', 400);
    }

    const { data: reglement, error: lecture } = await client
      .from('subscription_payments')
      .select('provider, provider_payment_id')
      .eq('id', id)
      .maybeSingle();
    if (lecture) {
      console.error(`facture : ${lecture.code} ${lecture.message}`);
      return fail('server_error', 'La facture n’a pas pu être lue.', 500);
    }
    if (!reglement) return fail('not_found', 'Règlement introuvable.', 404);

    try {
      const url = reglement.provider_payment_id
        ? await providerFor(reglement.provider)?.paymentInvoiceUrl?.(
          reglement.provider_payment_id,
        )
        : null;
      if (!url) {
        return fail('no_invoice', 'Ce règlement n’a pas de facture.', 404);
      }
      return json({ url });
    } catch (erreur) {
      console.error(`[${reglement.provider}] facture injoignable : ${erreur}`);
      return fail(
        'provider_unavailable',
        'La facture n’a pas pu être ouverte. Réessayez dans un instant.',
        502,
      );
    }
  }

  const { data, error } = await client.rpc('billing_portal_target', {});

  if (error) {
    console.error(`billing_portal_target : ${error.code} ${error.message}`);
    if (error.code === '42501') return fail('forbidden', error.message, 403);
    if (error.code === '22023') return fail('no_customer', error.message, 400);
    return fail('server_error', 'Le portail n’a pas pu être ouvert.', 500);
  }

  const cible = data as { provider: string; customer_id: string };
  const adaptateur = providerFor(cible.provider);
  if (!adaptateur?.createPortal) {
    return fail(
      'provider_unavailable',
      'Ce moyen de paiement n’a pas de portail.',
      400,
    );
  }

  try {
    const url = await adaptateur.createPortal(
      cible.customer_id,
      `${APP_ORIGIN}/subscription`,
    );
    return json({ url });
  } catch (erreur) {
    console.error(`[${cible.provider}] portail injoignable : ${erreur}`);
    return fail(
      'provider_unavailable',
      'Le portail n’a pas pu être ouvert. Réessayez dans un instant.',
      502,
    );
  }
});
