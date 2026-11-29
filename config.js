/* SPORTMAP – Inventaire des sites – configuration de la base Supabase (production)
   À COMPLÉTER : Supabase > Project Settings > API (ou Data API) :
     url = « Project URL », key = clé publique « anon » / « publishable ».
   NE JAMAIS mettre ici la clé « service_role » / « secret ».
   Une base de test pourra être ajoutée plus tard :  test: { url: "...", key: "..." }
   (bascule en cliquant sur le titre « Connexion » de la page de connexion, comme dans Stades 3M). */
window.SI_ENVS = {
  prod: { url: "https://A-COMPLETER.supabase.co", key: "A-COMPLETER" }
};
/* Carte : centre et zoom au démarrage (Montpellier) */
window.SI_CARTE = { centre: [43.6108, 3.8767], zoom: 12 };
