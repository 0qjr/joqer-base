JoqerConfig = JoqerConfig or {}

JoqerConfig.Craft = {
    TableName = 'Artisanat',
    Anim = { dict = 'mini@repair', clip = 'fixing_a_ped' },
    Recipes = {
        { item = 'sandwich', itemAmount = 1, time = 4, recipe = { bread = { itemAmount = 2 } } },
        { item = 'burger', itemAmount = 1, time = 6, recipe = { sandwich = { itemAmount = 1 }, bread = { itemAmount = 1 } } }
    }
}
