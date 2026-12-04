/* SPORTMAP – Inventaire des sites – configuration de la base Supabase (production)
   Supabase > Project Settings > API Keys :
     url = « Project URL », key = clé publique « anon » / « publishable ».
   NE JAMAIS mettre ici la clé « service_role » / « secret ».
   Une base de test pourra être ajoutée plus tard :  test: { url: "...", key: "..." }
   (bascule en cliquant sur le titre « Connexion » de la page de connexion, comme dans Stades 3M). */
window.SI_ENVS = {
  prod: { url: "https://sacezsuuueztyogmxjbd.supabase.co", key: "sb_publishable_Xb8SdznCcsfj9CUv31hIfg_ffyQigKP" }
};
/* Carte : centre et zoom au démarrage (Montpellier) */
window.SI_CARTE = { centre: [43.6108, 3.8767], zoom: 12 };
