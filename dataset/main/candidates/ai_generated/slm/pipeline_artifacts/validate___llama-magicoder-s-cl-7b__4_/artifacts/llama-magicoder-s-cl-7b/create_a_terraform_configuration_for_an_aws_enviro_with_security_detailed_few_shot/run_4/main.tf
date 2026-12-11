# Required ALB
resource "aws_lb" "example" {
  name               = "my-load-balancer"
  load_balancer_type = "application"

  # ... other configurations ...

  listener {
    # ... other configurations ...

    default_action {
      type = "authenticate-cognito"

      authenticate_cognito {
        user_pool_arn       = aws_cognito_user_pool.example.arn
        user_pool_client_id = aws_cognito_user_pool_client.example.id

        # ... other configurations ...
      }
    }
  }
}
