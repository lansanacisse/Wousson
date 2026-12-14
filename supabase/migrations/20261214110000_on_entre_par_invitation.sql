-- On entre dans une organisation par invitation, jamais d'office (#57)
--
-- Un responsable pouvait insérer lui-même une ligne dans
-- `organization_members` et y inscrire le compte de quelqu'un d'autre, sans
-- invitation ni accord. Les chemins légitimes (`accept_invitation`,
-- l'inscription, l'ouverture par l'équipe) sont tous des fonctions
-- `security definer` : le client n'a besoin d'aucun droit d'insertion.
--
-- `remove_member` et `set_member_duties` (#66, #71) distinguaient un compte
-- étranger d'un compte inexistant pour cette seule raison : il venait d'être
-- inscrit d'office.
--
-- LA MISE À JOUR SE BORNE AU RÔLE, AU STATUT ET AUX BLOCS. Changer
-- `user_id` ou `organization_id` d'une ligne reviendrait au même.

drop policy organization_members_insert on public.organization_members;

revoke insert, update, delete, truncate
  on public.organization_members from authenticated, anon;
grant update (role, status, duties)
  on public.organization_members to authenticated;
