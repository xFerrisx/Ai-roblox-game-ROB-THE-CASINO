--!strict
--[[
	UIKit.luau

	Small helpers to build the client UI in code. Every button is at least 44 px tall
	so it is easy to tap on a phone.
]]

local Theme = require(script.Parent.Theme)

local UIKit: any = {}

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = parent
end

UIKit.addCorner = addCorner
UIKit.addStroke = addStroke

export type LabelProps = {
	Name: string?,
	Text: string,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	TextSize: number?,
	Color: Color3?,
	Font: Enum.Font?,
	XAlignment: Enum.TextXAlignment?,
	YAlignment: Enum.TextYAlignment?,
	Wrapped: boolean?,
	LayoutOrder: number?,
	Parent: Instance?,
	ZIndex: number?,
}

function UIKit.label(props: LabelProps): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = props.Name or "Label"
	label.BackgroundTransparency = 1
	label.Text = props.Text
	label.Size = props.Size or UDim2.fromScale(1, 1)
	label.Position = props.Position or UDim2.fromScale(0, 0)
	label.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	label.TextSize = props.TextSize or 18
	label.TextColor3 = props.Color or Theme.text
	label.Font = props.Font or Theme.fontBody
	label.TextXAlignment = props.XAlignment or Enum.TextXAlignment.Center
	label.TextYAlignment = props.YAlignment or Enum.TextYAlignment.Center
	label.TextWrapped = props.Wrapped == true
	label.RichText = false
	label.LayoutOrder = props.LayoutOrder or 0
	label.ZIndex = props.ZIndex or 1
	label.Parent = props.Parent
	return label
end

export type ButtonProps = {
	Name: string?,
	Text: string,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	TextSize: number?,
	Color: Color3?,
	TextColor: Color3?,
	StrokeColor: Color3?,
	LayoutOrder: number?,
	Parent: Instance?,
	ZIndex: number?,
	OnClick: (() -> ())?,
}

function UIKit.button(props: ButtonProps): TextButton
	local button = Instance.new("TextButton")
	button.Name = props.Name or "Button"
	button.AutoButtonColor = true
	button.Text = props.Text
	button.Size = props.Size or UDim2.new(1, 0, 0, Theme.buttonHeight)
	button.Position = props.Position or UDim2.fromScale(0, 0)
	button.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	button.TextSize = props.TextSize or 18
	-- Never smaller than 44 px tall, even if a caller passes a small size.
	if button.Size.Y.Offset > 0 and button.Size.Y.Offset < Theme.buttonHeightSmall then
		button.Size = UDim2.new(
			button.Size.X.Scale,
			button.Size.X.Offset,
			button.Size.Y.Scale,
			Theme.buttonHeightSmall
		)
	end
	button.TextColor3 = props.TextColor or Theme.text
	button.Font = Theme.fontBold
	button.BackgroundColor3 = props.Color or Theme.deepBlueRaised
	button.BorderSizePixel = 0
	button.LayoutOrder = props.LayoutOrder or 0
	button.ZIndex = props.ZIndex or 2
	addCorner(button, Theme.corner)
	addStroke(button, props.StrokeColor or Theme.goldDark, 1)
	button.Parent = props.Parent
	if props.OnClick ~= nil then
		local onClick = props.OnClick
		button.Activated:Connect(function()
			onClick()
		end)
	end
	return button
end

-- Sets the visual disabled state of a button. The click handler stays off while disabled.
function UIKit.setButtonEnabled(button: TextButton, enabled: boolean, onClick: (() -> ())?)
	if enabled then
		button.BackgroundColor3 = Theme.deepBlueRaised
		button.TextColor3 = Theme.text
	else
		button.BackgroundColor3 = Theme.disabled
		button.TextColor3 = Theme.textDim
	end
	if onClick ~= nil then
		button:SetAttribute("UIKitEnabled", enabled)
	end
end

export type PanelProps = {
	Name: string?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Color: Color3?,
	StrokeColor: Color3?,
	Corner: number?,
	AutomaticSize: Enum.AutomaticSize?,
	LayoutOrder: number?,
	Parent: Instance?,
	ZIndex: number?,
}

function UIKit.panel(props: PanelProps): Frame
	local frame = Instance.new("Frame")
	frame.Name = props.Name or "Panel"
	frame.Size = props.Size or UDim2.fromScale(1, 1)
	frame.Position = props.Position or UDim2.fromScale(0, 0)
	frame.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	frame.BackgroundColor3 = props.Color or Theme.panel
	frame.BorderSizePixel = 0
	frame.AutomaticSize = props.AutomaticSize or Enum.AutomaticSize.None
	frame.LayoutOrder = props.LayoutOrder or 0
	frame.ZIndex = props.ZIndex or 1
	addCorner(frame, props.Corner or Theme.corner)
	addStroke(frame, props.StrokeColor or Theme.panelRaised, 1)
	frame.Parent = props.Parent
	return frame
end

export type ClearProps = {
	Background: Color3?,
	Placeholder: string?,
	Parent: Instance?,
	OnSubmit: ((string) -> ())?,
}

-- Single-line text box, 44 px tall, for codes such as a private lobby join code.
function UIKit.textBox(props: ClearProps): TextBox
	local box = Instance.new("TextBox")
	box.Name = "TextBox"
	box.Size = UDim2.new(1, 0, 0, Theme.buttonHeightSmall)
	box.BackgroundColor3 = Theme.background
	box.BorderSizePixel = 0
	box.Text = ""
	box.PlaceholderText = props.Placeholder or ""
	box.PlaceholderColor3 = Theme.textDim
	box.TextColor3 = Theme.text
	box.TextSize = 18
	box.Font = Theme.fontMono
	box.ClearTextOnFocus = false
	box.ZIndex = 2
	addCorner(box, Theme.corner)
	addStroke(box, Theme.panelRaised, 1)
	box.Parent = props.Parent
	if props.OnSubmit ~= nil then
		local onSubmit = props.OnSubmit
		box.FocusLost:Connect(function(enterPressed: boolean)
			if enterPressed then
				onSubmit(box.Text)
			end
		end)
	end
	return box
end

-- Scrollable vertical list with a UIListLayout. Children need LayoutOrder to sort.
function UIKit.scrollList(props: {
	Name: string?,
	Size: UDim2?,
	Position: UDim2?,
	Padding: number?,
	Parent: Instance?,
}): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Name = props.Name or "List"
	list.Size = props.Size or UDim2.new(1, 0, 1, 0)
	list.Position = props.Position or UDim2.fromScale(0, 0)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Theme.goldDark
	list.CanvasSize = UDim2.new(0, 0, 0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ZIndex = 1
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, props.Padding or 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	list.Parent = props.Parent
	return list
end

-- Returns the UIStroke child of a GuiObject, or nil. UIStroke is a child, not a property.
function UIKit.strokeOf(guiObject: Instance): UIStroke?
	local stroke = guiObject:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil and stroke:IsA("UIStroke") then
		return stroke
	end
	return nil
end

function UIKit.clearChildren(parent: Instance)
	for _, child in ipairs(parent:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

return UIKit
