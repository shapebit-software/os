// What the screens make of a person's name.
.pragma library

// The first letters of the first two words: "Alex Rivera" is "AR".
function initials(name) {
    return name.split(/\s+/).filter(word => word !== "").slice(0, 2).map(word => word[0].toUpperCase()).join("");
}
