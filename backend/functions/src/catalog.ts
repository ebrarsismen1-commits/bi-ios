// The Ada shop. `seed.ts` writes these to `adan_items/{itemId}`; the app reads them from there
// and `purchaseAdanItem` charges the stored price. Every piece has a drawing in the app,
// bundled as the image `Ada-<itemId>`: a piece without one does not belong here.

export type CatalogItem = {
  itemId: string;
  priceCoins: number;
  /** A unique piece can be owned once. */
  ownershipMode: "stackable" | "unique";
  /** Only active pieces are for sale. */
  active: boolean;
  localization: Record<"en" | "tr", { name: string }>;
  variants: { variantId: string; enabled: boolean }[];
};

function item(
  itemId: string,
  priceCoins: number,
  tr: string,
  en: string,
  ownershipMode: CatalogItem["ownershipMode"] = "stackable",
): CatalogItem {
  return {
    itemId,
    priceCoins,
    ownershipMode,
    active: true,
    localization: { en: { name: en }, tr: { name: tr } },
    variants: [{ variantId: "default", enabled: true }],
  };
}

export const CATALOG: CatalogItem[] = [
  // Paths and small nature
  item("botanical_stone_path", 60, "Taş Patika", "Stone Path"),
  item("ada_stone_path_corner", 60, "Köşe Taş Patika", "Corner Stone Path"),
  item("ada_wooden_path", 60, "Ahşap Patika", "Wooden Path"),
  item("ada_stepping_stones", 60, "Adım Taşları", "Stepping Stones"),
  item("ada_decorative_grass", 65, "Sahil Otu", "Coastal Grass"),
  item("ada_small_rocks", 65, "Küçük Kayalar", "Small Rocks"),
  // Plants
  item("botanical_ivory_wildflowers", 80, "Fildişi Kır Çiçekleri", "Ivory Wildflowers"),
  item("ada_pink_flowers", 85, "Pembe Çiçekler", "Pink Flowers"),
  item("ada_lavender", 95, "Lavanta", "Lavender"),
  item("ada_flowering_bush", 110, "Çiçekli Çalı", "Flowering Bush"),
  item("botanical_olive_tree", 220, "Zeytin Ağacı", "Olive Tree"),
  item("ada_palm", 220, "Palmiye", "Palm"),
  // Furniture and decor
  item("botanical_small_lantern", 130, "Küçük Fener", "Small Lantern"),
  item("botanical_simple_wooden_bench", 160, "Sade Ahşap Bank", "Simple Wooden Bench"),
  item("ada_cafe_table", 170, "Kafe Masası", "Café Table"),
  item("ada_small_fountain", 350, "Küçük Çeşme", "Small Fountain"),
  // Buildings: one of each
  item("ada_wellness_cafe", 700, "Wellness Kafe", "Wellness Café", "unique"),
  item("botanical_garden_glasshouse", 750, "Bahçe Serası", "Garden Glasshouse", "unique"),
  item("ada_smoothie_bar", 750, "Smoothie Bar", "Smoothie Bar", "unique"),
  item("ada_yoga_deck", 800, "Yoga Güvertesi", "Yoga Deck", "unique"),
  item("ada_breakfast_house", 900, "Kahvaltı Evi", "Breakfast House", "unique"),
  item("ada_reading_corner", 950, "Okuma Köşesi", "Reading Corner", "unique"),
  item("ada_wellness_spa", 1200, "Wellness Spa", "Wellness Spa", "unique"),
];
