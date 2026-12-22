using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;

namespace Mixtape.UI
{
    /// <summary>
    /// Réglages de performance selon la carte graphique.
    /// Sur un PC sans accélération graphique complète (WPF « Tier » &lt; 2), on enlève les ombres
    /// et on ralentit les animations décoratives pour garder des paroles fluides.
    /// </summary>
    public static class Perf
    {
        public static readonly bool Light = (RenderCapability.Tier >> 16) < 2;

        /// <summary>Aucune carte graphique (machine virtuelle, pilote absent) : tout est dessiné par le processeur.</summary>
        public static readonly bool Software = (RenderCapability.Tier >> 16) == 0;

        private static bool _done;

        /// <summary>À appeler une fois au démarrage.</summary>
        public static void Init()
        {
            if (_done) return;
            _done = true;
            // Les animations lentes (fond qui dérive, pochette qui flotte) n'ont pas besoin de 60 images/s
            Timeline.DesiredFrameRateProperty.OverrideMetadata(typeof(Timeline),
                new FrameworkPropertyMetadata { DefaultValue = Software ? 12 : Light ? 30 : 60 });
        }

        public static Effect Shadow(double blur, double depth, double opacity, double direction = 315)
        {
            if (Light) return null;
            var e = new DropShadowEffect
            {
                BlurRadius = blur,
                ShadowDepth = depth,
                Opacity = opacity,
                Direction = direction,
                RenderingBias = RenderingBias.Performance,
            };
            e.Freeze();
            return e;
        }
    }
}
