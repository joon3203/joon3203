using UnityEngine;

namespace MangukLedger
{
    [RequireComponent(typeof(CharacterController))]
    public sealed class MangukProtagonist : MonoBehaviour
    {
        public Transform cameraPivot;
        public Transform artRoot;
        public Transform leftArm, rightArm, leftLeg, rightLeg;
        public MangukDirector director;
        public float walkSpeed = 3.7f;
        public float runSpeed = 6.2f;
        public float yaw = 21f;
        public float pitch = 13f;
        private float verticalSpeed;
        private float stride;
        private CharacterController controller;
        private Camera followCamera;
        private Vector3 cameraVelocity;
        private readonly float minPitch = -17f;
        private readonly float maxPitch = 62f;
        private float dodgeUntil;
        private Vector3 dodgeVector;

        private void Start()
        {
            controller = GetComponent<CharacterController>();
            followCamera = Camera.main;
        }

        private void Update()
        {
            if (director == null || controller == null || followCamera == null) return;
            if (director.InputBlocked)
            {
                Animate(0f);
                return;
            }

            if (Input.GetMouseButton(1))
            {
                yaw += Input.GetAxis("Mouse X") * 3.1f;
                pitch -= Input.GetAxis("Mouse Y") * 2.4f;
                pitch = Mathf.Clamp(pitch, minPitch, maxPitch);
            }

            Vector3 move = Vector3.zero;
            Vector3 forward = Quaternion.Euler(0f, yaw, 0f) * Vector3.forward;
            Vector3 right = Quaternion.Euler(0f, yaw, 0f) * Vector3.right;
            move = forward * Input.GetAxisRaw("Vertical") + right * Input.GetAxisRaw("Horizontal");
            if (move.sqrMagnitude > 1f) move.Normalize();

            float speed = Input.GetKey(KeyCode.LeftShift) ? runSpeed : walkSpeed;
            if (Input.GetKeyDown(KeyCode.Space) && move.sqrMagnitude > 0.05f)
            {
                dodgeVector = move.normalized;
                dodgeUntil = Time.time + 0.25f;
            }
            if (Time.time < dodgeUntil)
            {
                move = dodgeVector;
                speed = 10f;
            }

            if (move.sqrMagnitude > 0.02f)
            {
                Quaternion next = Quaternion.LookRotation(move.normalized, Vector3.up);
                artRoot.rotation = Quaternion.Slerp(artRoot.rotation, next, Time.deltaTime * 11f);
            }

            verticalSpeed = controller.isGrounded ? -0.6f : Mathf.Max(verticalSpeed - 18f * Time.deltaTime, -24f);
            Vector3 delta = move * (speed * Time.deltaTime) + Vector3.up * (verticalSpeed * Time.deltaTime);
            controller.Move(delta);
            // World bounds keep the player out of the river and beyond the authored demo.
            Vector3 p = transform.position;
            p.x = Mathf.Clamp(p.x, -53f, 25.5f);
            p.z = Mathf.Clamp(p.z, -52f, 53f);
            transform.position = p;
            Animate(move.magnitude * speed / runSpeed);
        }

        private void LateUpdate()
        {
            if (director == null || followCamera == null || director.CinematicActive) return;
            Vector3 target = transform.position + Vector3.up * 1.4f;
            Quaternion rotation = Quaternion.Euler(pitch, yaw, 0f);
            Vector3 desired = target - rotation * Vector3.forward * 5.15f;
            RaycastHit hit;
            Vector3 direction = desired - target;
            if (Physics.SphereCast(target, 0.28f, direction.normalized, out hit, direction.magnitude, Physics.DefaultRaycastLayers, QueryTriggerInteraction.Ignore))
                desired = target + direction.normalized * Mathf.Max(1.25f, hit.distance - 0.25f);
            followCamera.transform.position = Vector3.SmoothDamp(followCamera.transform.position, desired, ref cameraVelocity, 0.11f);
            followCamera.transform.rotation = Quaternion.Slerp(followCamera.transform.rotation, rotation, Time.deltaTime * 8f);
        }

        private void Animate(float strength)
        {
            stride += Time.deltaTime * (3.5f + strength * 9f);
            float a = Mathf.Sin(stride) * strength * 31f;
            if (leftArm != null) leftArm.localRotation = Quaternion.Euler(a * 0.7f, 0f, 0f);
            if (rightArm != null) rightArm.localRotation = Quaternion.Euler(-a * 0.7f, 0f, 0f);
            if (leftLeg != null) leftLeg.localRotation = Quaternion.Euler(-a, 0f, 0f);
            if (rightLeg != null) rightLeg.localRotation = Quaternion.Euler(a, 0f, 0f);
        }
    }
}
