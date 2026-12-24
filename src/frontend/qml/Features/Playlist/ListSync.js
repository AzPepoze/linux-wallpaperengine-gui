.pragma library

// Makes a ListModel hold one row per value, in order. Rows are inserted, moved
// or removed one at a time, so only the rows that really changed animate.
function sync(model, values, key) {
    for (let i = model.count - 1; i >= 0; i--) {
        if (values.indexOf(model.get(i)[key]) < 0)
            model.remove(i, 1);
    }
    for (let i = 0; i < values.length; i++) {
        const from = positionOf(model, key, values[i], i);
        if (from < 0)
            model.insert(i, rowFor(key, values[i]));
        else if (from !== i)
            model.move(from, i, 1);
    }
    if (model.count > values.length)
        model.remove(values.length, model.count - values.length);
}

function positionOf(model, key, value, start) {
    for (let i = start; i < model.count; i++) {
        if (model.get(i)[key] === value)
            return i;
    }
    return -1;
}

function rowFor(key, value) {
    const row = {};
    row[key] = value;
    return row;
}
