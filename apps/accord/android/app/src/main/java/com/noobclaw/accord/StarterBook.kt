package com.noobclaw.accord

object StarterBook {
    fun create(): Book {
        val library = listOf(
            seed("Bergamot oil", "Citrus", Tier.TOP, 1.0, "Fresh, sparkling, slightly floral peel"),
            seed("Lemon oil", "Citrus", Tier.TOP, 1.0, "Bright zest, juicy"),
            seed("Sweet orange oil", "Citrus", Tier.TOP, 1.0, "Sweet, round orange peel"),
            seed("Pink grapefruit oil", "Citrus", Tier.TOP, 1.0, "Bitter-fresh, sulphury sparkle"),
            seed("Mandarin oil", "Citrus", Tier.TOP, 1.0, "Soft, sweet, slightly aldehydic"),
            seed("Lime oil (distilled)", "Citrus", Tier.TOP, 1.0, "Sharp, candied lime"),
            seed("Dihydromyrcenol", "Citrus", Tier.TOP_HEART, 1.0, "Clean metallic citrus, laundry fresh"),
            seed("Petitgrain oil", "Green", Tier.TOP_HEART, 1.0, "Green, woody leaf, bitter orange"),
            seed("Galbanum oil", "Green", Tier.TOP_HEART, 0.1, "Intense green, snapped stems"),
            seed("cis-3-Hexenol", "Green", Tier.TOP, 0.1, "Cut grass"),
            seed("Lavender oil", "Aromatic", Tier.TOP_HEART, 1.0, "Herbal, floral, camphor edge"),
            seed("Rosemary oil", "Aromatic", Tier.TOP, 1.0, "Camphoraceous, herbal"),
            seed("Clary sage oil", "Aromatic", Tier.HEART, 1.0, "Herbal, tea-like, ambery"),
            seed("Linalool", "Floral", Tier.TOP_HEART, 1.0, "Fresh floral-woody, lily of the valley hint"),
            seed("Linalyl acetate", "Floral", Tier.TOP, 1.0, "Bergamot-lavender, fruity"),
            seed("Methyl dihydrojasmonate", "Floral", Tier.HEART, 1.0, "Transparent jasmine, airy"),
            seed("Phenylethyl alcohol", "Floral", Tier.HEART, 1.0, "Soft rose petals"),
            seed("Geraniol", "Floral", Tier.HEART, 1.0, "Rosy, slightly citrus"),
            seed("Citronellol", "Floral", Tier.HEART, 1.0, "Fresh rose, waxy"),
            seed("Benzyl acetate", "Floral", Tier.TOP_HEART, 1.0, "Jasmine, pear-like"),
            seed("Geranium oil", "Floral", Tier.HEART, 1.0, "Rosy, minty-green"),
            seed("Jasmine absolute", "Floral", Tier.HEART, 0.1, "Rich, indolic, fruity jasmine"),
            seed("Ylang ylang oil", "Floral", Tier.HEART, 1.0, "Creamy, banana-floral"),
            seed("Indole", "Animalic", Tier.HEART, 0.01, "Animalic white-flower depth"),
            seed("alpha-Ionone", "Powdery", Tier.HEART, 1.0, "Violet, orris, woody"),
            seed("Heliotropin", "Powdery", Tier.HEART_BASE, 0.1, "Almond-cherry powder"),
            seed("gamma-Decalactone", "Fruity", Tier.HEART_BASE, 0.1, "Creamy peach"),
            seed("Ethyl maltol", "Gourmand", Tier.HEART, 0.1, "Candy floss, caramel"),
            seed("Pink pepper oil", "Spicy", Tier.TOP, 1.0, "Rosy, peppery sparkle"),
            seed("Black pepper oil", "Spicy", Tier.TOP, 1.0, "Dry, crackling pepper"),
            seed("Cardamom oil", "Spicy", Tier.TOP_HEART, 1.0, "Cool, eucalyptus-spice"),
            seed("Clove bud oil", "Spicy", Tier.HEART, 0.1, "Warm, sweet clove"),
            seed("Atlas cedarwood oil", "Woody", Tier.BASE, 1.0, "Sweet, dry pencil shavings"),
            seed("Virginia cedarwood oil", "Woody", Tier.HEART_BASE, 1.0, "Dry, clean cedar"),
            seed("Australian sandalwood oil", "Woody", Tier.BASE, 1.0, "Creamy, soft wood"),
            seed("Vetiver oil", "Woody", Tier.BASE, 1.0, "Smoky, earthy roots"),
            seed("Patchouli oil", "Woody", Tier.BASE, 1.0, "Earthy, dark, camphor-chocolate"),
            seed("Guaiacwood oil", "Woody", Tier.BASE, 1.0, "Smoky rose-wood"),
            seed("OTNE", "Woody", Tier.BASE, 1.0, "Velvety cedar-amber glow"),
            seed("Labdanum resinoid", "Amber", Tier.BASE, 0.5, "Dark, leathery amber"),
            seed("Benzoin resinoid", "Amber", Tier.BASE, 0.5, "Vanillic, balsamic"),
            seed("Ambroxide", "Amber", Tier.BASE, 0.1, "Warm mineral amber, skin-like"),
            seed("Vanillin", "Gourmand", Tier.BASE, 0.1, "Vanilla"),
            seed("Ethyl vanillin", "Gourmand", Tier.BASE, 0.1, "Intense creamy vanilla"),
            seed("Tonka bean absolute", "Gourmand", Tier.BASE, 0.1, "Hay, almond, tobacco sweetness"),
            seed("Coumarin", "Powdery", Tier.BASE, 0.1, "Hay, tonka, warm powder"),
            seed("Ethylene brassylate", "Musk", Tier.BASE, 1.0, "Clean, sweet white musk"),
            seed("Pentadecanolide", "Musk", Tier.BASE, 0.1, "Soft, powdery musk"),
            seed("HHCB", "Musk", Tier.BASE, 0.5, "Floral laundry musk"),
            seed("Watermelon ketone", "Aquatic", Tier.TOP_HEART, 0.01, "Marine, melon, sea breeze"),
            seed("Isobutyl quinoline", "Leather", Tier.HEART, 0.01, "Earthy green leather"),
            seed("Birch tar oil", "Leather", Tier.BASE, 0.01, "Smoky, tarry leather"),
            Material("alcohol", "Perfumer’s alcohol", Tier.CARRIER, "Other")
        )
        val formula = Formula("001", "Bergamot Cologne", listOf(
            Line("Bergamot oil", 3.0), Line("Geranium oil", 1.8),
            Line("Australian sandalwood oil", 12.0, 0.1, "DPG"), Line("alcohol", 13.2)
        ))
        return Book(library, listOf(formula))
    }

    private fun seed(name: String, family: String, tier: Tier, dilution: Double, odor: String) =
        Material(name, name, tier, family, dilution, odor = odor)
}
