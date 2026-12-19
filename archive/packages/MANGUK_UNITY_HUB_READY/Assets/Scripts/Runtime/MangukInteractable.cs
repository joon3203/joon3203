using UnityEngine;

namespace MangukLedger
{
    public sealed class MangukInteractable : MonoBehaviour
    {
        public string displayName;
        public string hint;
        public int actionId;
        public float distance = 3.4f;
        public Transform indicator;
        private Vector3 originalIndicatorPosition;

        private void Start()
        {
            if (indicator != null) originalIndicatorPosition = indicator.localPosition;
        }
        private void Update()
        {
            if (indicator != null)
            {
                indicator.localPosition = originalIndicatorPosition + Vector3.up * (Mathf.Sin(Time.time * 2.2f) * 0.08f);
                indicator.Rotate(Vector3.up, Time.deltaTime * 32f, Space.Self);
            }
        }
    }
}
