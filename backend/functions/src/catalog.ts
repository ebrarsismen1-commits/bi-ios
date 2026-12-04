// The Ada shop. `seed.ts` writes these to `adan_items/{itemId}`; the app reads them from there
// and `purchaseAdanItem` charges the stored price.

export type CatalogItem = {
  itemId: string;
  priceCoins: number;
  /** A unique piece can be owned once. */
  ownershipMode: "stackable" | "unique";
  /** Only active pieces are for sale. */
  active: boolean;
  localization: Record<"en" | "tr", { name: string; description: string }>;
  variants: { variantId: string; enabled: boolean }[];
};

function item(
  itemId: string,
  priceCoins: number,
  tr: [string, string],
  en: [string, string],
  variantIds: string[],
  ownershipMode: CatalogItem["ownershipMode"] = "stackable",
): CatalogItem {
  return {
    itemId,
    priceCoins,
    ownershipMode,
    active: true,
    localization: { en: { name: en[0], description: en[1] }, tr: { name: tr[0], description: tr[1] } },
    variants: variantIds.map((variantId) => ({ variantId, enabled: true })),
  };
}

export const CATALOG: CatalogItem[] = [
  item("botanical_stone_path", 60,
    ["Taş Patika", "Bahçe bölümlerini bağlayan tek bir taş patika parçası."],
    ["Stone Path", "A single stone path section that connects garden areas."],
    ["irregular_stone", "cut_stone"]),
  item("botanical_ivory_wildflowers", 80,
    ["Fildişi Kır Çiçekleri", "Küçük bir fildişi kır çiçeği kümesi."],
    ["Ivory Wildflowers", "A small cluster of ivory meadow flowers."],
    ["meadow_ivory", "meadow_blush"]),
  item("botanical_sage_shrub", 90,
    ["Adaçayı Çalısı", "Yumuşak hatlı, adaçayı tonlarında kompakt çalı."],
    ["Sage Shrub", "A compact rounded shrub in muted sage tones."],
    ["rounded_sage", "natural_forest"]),
  item("botanical_terracotta_planter", 110,
    ["Pişmiş Toprak Saksı", "Botanik köşeler için yapraklı, dokulu saksı."],
    ["Terracotta Planter", "A leafy textured planter for botanical corners."],
    ["ribbed_terracotta", "ribbed_ivory", "smooth_terracotta"]),
  item("botanical_blush_peonies", 120,
    ["Pudra Şakayıklar", "Dolgun çiçekli yumuşak tonlu şakayık kümesi."],
    ["Blush Peonies", "A full cluster of peonies in soft botanical tones."],
    ["full_blush", "full_ivory"]),
  item("botanical_small_lantern", 130,
    ["Küçük Fener", "Yumuşak bir ortam ışığı veren küçük bahçe feneri."],
    ["Small Lantern", "A small garden lantern with a soft ambient glow."],
    ["classic_terracotta", "classic_ivory"]),
  item("botanical_simple_wooden_bench", 160,
    ["Sade Ahşap Bank", "Sakin bir dinlenme köşesi için sade çıtalı bank."],
    ["Simple Wooden Bench", "A quiet slatted bench for a restful corner."],
    ["slatted_natural_wood", "slatted_ivory"]),
  item("botanical_round_tea_table", 190,
    ["Yuvarlak Çay Masası", "Küçük ada molaları için yuvarlak yan masa."],
    ["Round Tea Table", "A round side table for small island pauses."],
    ["round_natural_wood", "round_stone"]),
  item("botanical_olive_tree", 220,
    ["Zeytin Ağacı", "Gümüş yeşili yapraklarıyla dengeli bir ada ağacı."],
    ["Olive Tree", "A balanced island tree with silver-green foliage."],
    ["young_sage", "mature_sage"]),
  item("botanical_cypress_tree", 260,
    ["Servi Ağacı", "Dikey formuyla adaya yükseklik katan koyu yeşil servi."],
    ["Cypress Tree", "A deep forest cypress that adds height to the island."],
    ["columnar_forest"]),
  item("botanical_stone_birdbath", 340,
    ["Taş Kuş Banyosu", "Bahçeye sakin bir odak noktası ekleyen taş yalak."],
    ["Stone Birdbath", "A stone basin that creates a calm garden focal point."],
    ["classic_stone"]),
  item("botanical_lily_pond", 480,
    ["Nilüfer Göleti", "Bitkisel ayrıntıları olan sakin, sığ ada göleti."],
    ["Lily Pond", "A calm shallow island pond with botanical detail."],
    ["natural_botanical", "formal_stone"]),
  item("botanical_garden_glasshouse", 750,
    ["Bahçe Serası", "Koleksiyonun bitkilerini bir araya getiren kemerli sera."],
    ["Garden Glasshouse", "An arched glasshouse that anchors the botanical collection."],
    ["arched_forest", "arched_ivory"], "unique"),
  item("botanical_garden_pavilion", 900,
    ["Botanik Köşk", "Adanın merkezinde yer alabilecek açık bahçe köşkü."],
    ["Botanical Pavilion", "An open garden pavilion designed as an island centerpiece."],
    ["open_natural_wood"], "unique"),
];
