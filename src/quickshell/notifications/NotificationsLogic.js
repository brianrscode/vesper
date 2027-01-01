.pragma library

// Recorta el historial a las `limit` notificaciones más nuevas. El servicio inserta
// cada notificación nueva arriba (índice 0), así que se eliminan las del final.
// Un límite no positivo desactiva el recorte.
function trimHistory(model, limit) {
    if (!(limit > 0)) return;
    const excess = model.count - limit;
    if (excess > 0) model.remove(limit, excess);
}
