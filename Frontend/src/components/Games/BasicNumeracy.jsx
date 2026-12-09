const BasicNumeracy = () => {
  return (
    <iframe
      className="godot-game-frame"
      title="Basic Numeracy game"
      src={`${import.meta.env.BASE_URL}games/basic-numeracy/BasicNumeracy.html`}
      allow="autoplay; fullscreen; gamepad; pointer-lock"
      allowFullScreen
    />
  )
}

export default BasicNumeracy